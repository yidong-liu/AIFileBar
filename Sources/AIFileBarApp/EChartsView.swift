import Foundation
import SwiftUI
import WebKit

struct EChartsView: NSViewRepresentable {
    let optionJSON: String
    var minHeight: CGFloat = 280

    func makeCoordinator() -> Coordinator {
        Coordinator(optionJSON: optionJSON)
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.setValue(true, forKey: "developerExtrasEnabled")
        configuration.setURLSchemeHandler(context.coordinator, forURLScheme: Self.localScheme)
        configuration.userContentController.addUserScript(Self.consoleBridgeScript)
        configuration.userContentController.add(context.coordinator, name: Coordinator.logHandlerName)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.setValue(false, forKey: "drawsBackground")
        webView.navigationDelegate = context.coordinator
        loadLocalChartShell(into: webView)
        return webView
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: Coordinator.logHandlerName)
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.optionJSON = optionJSON

        if webView.url == nil {
            loadLocalChartShell(into: webView)
            return
        }

        guard context.coordinator.didFinishLoad else {
            return
        }

        context.coordinator.pushOptionIfReady(on: webView)
    }

    private func loadLocalChartShell(into webView: WKWebView) {
        let htmlURL = Bundle.module.url(forResource: "chart-shell", withExtension: "html")
            ?? Bundle.module.url(forResource: "chart-shell", withExtension: "html", subdirectory: "ECharts")

        guard let htmlURL else {
            AppDebugLogger.error("echarts_shell_missing")
            webView.loadHTMLString(Self.fallbackHTML(message: "Missing chart-shell.html in bundle."), baseURL: nil)
            return
        }

        let shellURL = Self.localResourceURL(for: htmlURL.lastPathComponent)
        AppDebugLogger.info("echarts_shell_load path=\(htmlURL.path) shell=\(shellURL.absoluteString)")
        webView.load(URLRequest(url: shellURL))
    }

    private static let localScheme = "aifilebar"

    private static func localResourceURL(for resourceName: String) -> URL {
        URL(string: "\(localScheme)://bundle/\(resourceName)")!
    }

    private static func fallbackHTML(message: String) -> String {
        """
        <!DOCTYPE html>
        <html>
        <body style="margin:0;font-family:-apple-system,BlinkMacSystemFont,'SF Pro Text',sans-serif;background:transparent;color:#94A3B8;display:flex;align-items:center;justify-content:center;height:100%;">
          <div>\(message)</div>
        </body>
        </html>
        """
    }

    private static let consoleBridgeScript = WKUserScript(source: """
        (function() {
          if (window.__aiFileBarConsoleBridgeInstalled) return;
          window.__aiFileBarConsoleBridgeInstalled = true;

          function post(level, value) {
            try {
              var message = typeof value === 'string' ? value : JSON.stringify(value);
              window.webkit.messageHandlers.echartsLog.postMessage(level + ': ' + message);
            } catch (_) {}
          }

          ['log', 'warn', 'error'].forEach(function(level) {
            var original = console[level];
            console[level] = function() {
              try { post(level, Array.prototype.slice.call(arguments).join(' ')); } catch (_) {}
              if (original) original.apply(console, arguments);
            };
          });

          window.addEventListener('error', function(event) {
            post('page-error', event.message || 'unknown error');
          });

          window.addEventListener('unhandledrejection', function(event) {
            post('promise-rejection', event.reason || 'unknown rejection');
          });
        })();
        """, injectionTime: .atDocumentStart, forMainFrameOnly: true)

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler, WKURLSchemeHandler {
        static let logHandlerName = "echartsLog"

        var optionJSON: String
        var didFinishLoad = false
        private var lastPushedOptionJSON: String?

        init(optionJSON: String) {
            self.optionJSON = optionJSON
            AppDebugLogger.info("echarts_coordinator_init optionBytes=\(optionJSON.utf8.count)")
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            didFinishLoad = true
            AppDebugLogger.info("echarts_did_finish url=\(webView.url?.absoluteString ?? "nil")")
            inspectPageState(on: webView)
            pushOptionIfReady(on: webView)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            didFinishLoad = false
            AppDebugLogger.error("echarts_nav_failed error=\(error.localizedDescription)")
            webView.loadHTMLString(EChartsView.fallbackHTML(message: "Chart load failed: \(error.localizedDescription)"), baseURL: nil)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            didFinishLoad = false
            AppDebugLogger.error("echarts_provisional_failed error=\(error.localizedDescription)")
            webView.loadHTMLString(EChartsView.fallbackHTML(message: "Chart load failed: \(error.localizedDescription)"), baseURL: nil)
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == Self.logHandlerName else { return }
            AppDebugLogger.info("echarts_page_log \(message.body)")
        }

        func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
            guard let url = urlSchemeTask.request.url else {
                AppDebugLogger.error("echarts_bad_request_url")
                urlSchemeTask.didFailWithError(NSError(domain: NSURLErrorDomain, code: NSURLErrorBadURL))
                return
            }

            guard let resourceURL = Self.bundleResourceURL(for: url) else {
                AppDebugLogger.error("echarts_resource_missing url=\(url.absoluteString)")
                urlSchemeTask.didFailWithError(NSError(domain: NSURLErrorDomain, code: NSURLErrorFileDoesNotExist))
                return
            }

            do {
                let data = try Data(contentsOf: resourceURL)
                let response = URLResponse(
                    url: url,
                    mimeType: Self.mimeType(for: resourceURL.pathExtension),
                    expectedContentLength: data.count,
                    textEncodingName: resourceURL.pathExtension == "html" ? "utf-8" : nil
                )
                AppDebugLogger.info("echarts_resource_served url=\(url.absoluteString) file=\(resourceURL.lastPathComponent)")
                urlSchemeTask.didReceive(response)
                urlSchemeTask.didReceive(data)
                urlSchemeTask.didFinish()
            } catch {
                AppDebugLogger.error("echarts_resource_failed url=\(url.absoluteString) error=\(error.localizedDescription)")
                urlSchemeTask.didFailWithError(error)
            }
        }

        func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {
            // No streaming work to cancel; resources are served in one shot.
        }

        func pushOptionIfReady(on webView: WKWebView) {
            guard lastPushedOptionJSON != optionJSON else { return }
            lastPushedOptionJSON = optionJSON

            AppDebugLogger.info("echarts_push_option bytes=\(optionJSON.utf8.count)")
            let script = "window.__updateChart(\(optionJSON));"
            webView.evaluateJavaScript(script) { _, error in
                if let error {
                    self.lastPushedOptionJSON = nil
                    AppDebugLogger.error("echarts_update_failed error=\(error.localizedDescription)")
                } else {
                    AppDebugLogger.info("echarts_update_ok")
                    self.inspectPageState(on: webView)
                }
            }
        }

        private func inspectPageState(on webView: WKWebView) {
            let script = """
            JSON.stringify({
              readyState: document.readyState,
              href: window.location.href,
              hasEcharts: !!window.echarts,
              echartsType: typeof window.echarts,
              hasUpdateChart: typeof window.__updateChart === 'function',
              chartElementExists: !!document.getElementById('chart'),
              chartClientHeight: document.getElementById('chart') ? document.getElementById('chart').clientHeight : 0,
              bodyClientHeight: document.body ? document.body.clientHeight : 0,
              scriptSources: Array.from(document.scripts).map(function(script) { return script.src || '[inline]'; }),
              bodyText: document.body ? document.body.innerText : ''
            })
            """

            webView.evaluateJavaScript(script) { result, error in
                if let error {
                    AppDebugLogger.error("echarts_inspect_failed error=\(error.localizedDescription)")
                    return
                }

                guard let state = result as? String else {
                    AppDebugLogger.warning("echarts_page_state_unexpected result=\(String(describing: result))")
                    return
                }

                if state.contains("\"hasEcharts\":false") {
                    AppDebugLogger.error("echarts_runtime_missing \(state)")
                } else {
                    AppDebugLogger.info("echarts_page_state \(state)")
                }
            }
        }

        private static func bundleResourceURL(for url: URL) -> URL? {
            guard url.scheme == EChartsView.localScheme else { return nil }
            let resourceName = url.lastPathComponent
            let resourcePath = Bundle.module.resourceURL?.appendingPathComponent(resourceName)
            if let resourcePath, FileManager.default.fileExists(atPath: resourcePath.path) {
                return resourcePath
            }
            return nil
        }

        private static func mimeType(for pathExtension: String) -> String {
            switch pathExtension.lowercased() {
            case "html":
                return "text/html"
            case "js":
                return "application/javascript"
            case "css":
                return "text/css"
            case "json":
                return "application/json"
            case "svg":
                return "image/svg+xml"
            default:
                return "application/octet-stream"
            }
        }
    }
}
