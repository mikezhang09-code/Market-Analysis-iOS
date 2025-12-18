//
//  WebView.swift
//  Portfolio_Management
//
//  Created by assistant on 2025/12/17.
//

import Foundation
import SwiftUI
import WebKit

// A URL scheme handler that serves files from the app bundle for the custom scheme "app-bundle://".
// This lets us provide a SPA fallback by returning index.html for unknown paths.
final class AppBundleURLSchemeHandler: NSObject, WKURLSchemeHandler {
    private let webContentBundleURL: URL

    init(webContentBundleURL: URL) {
        self.webContentBundleURL = webContentBundleURL
        super.init()
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(NSError(domain: "AppBundleURLSchemeHandler", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"]))
            return
        }

        // Map the incoming URL path to a resource inside the webContentBundleURL folder.
        // Example: app-bundle://index.html -> <webContentBundleURL>/index.html
        var path = url.path
        if path.isEmpty || path == "/" {
            path = "/index.html"
        }

        // Resolve the file URL in the web content folder
        let fileURL = webContentBundleURL.appendingPathComponent(path)

        // If file doesn't exist, fall back to index.html (SPA fallback)
        var servingURL = fileURL
        if !FileManager.default.fileExists(atPath: servingURL.path) {
            servingURL = webContentBundleURL.appendingPathComponent("index.html")
        }

        do {
            let data = try Data(contentsOf: servingURL)
            let mimeType = mimeTypeForPath(servingURL.path)
            let response = URLResponse(url: url, mimeType: mimeType, expectedContentLength: data.count, textEncodingName: nil)
            urlSchemeTask.didReceive(response)
            urlSchemeTask.didReceive(data)
            urlSchemeTask.didFinish()
        } catch {
            urlSchemeTask.didFailWithError(error)
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        // no-op
    }

    private func mimeTypeForPath(_ path: String) -> String {
        let ext = (path as NSString).pathExtension.lowercased()
        switch ext {
        case "html": return "text/html"
        case "js": return "application/javascript"
        case "css": return "text/css"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "svg": return "image/svg+xml"
        case "json": return "application/json"
        case "woff": return "font/woff"
        case "woff2": return "font/woff2"
        case "ttf": return "font/ttf"
        case "map": return "application/json"
        default: return "application/octet-stream"
        }
    }
}

struct WebView: UIViewRepresentable {
    typealias UIViewType = WKWebView

    private let bundleFolderName = "WebContent"
    private let scheme = "app-bundle"

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let userContentController = WKUserContentController()
        config.userContentController = userContentController

        // Register the custom scheme handler to serve files from the app bundle
        // Check if WebContent folder exists, otherwise use bundle root
        if let resourceURL = Bundle.main.resourceURL {
            let webContentURL = resourceURL.appendingPathComponent(bundleFolderName)
            var isDir: ObjCBool = false
            let webContentExists = FileManager.default.fileExists(atPath: webContentURL.path, isDirectory: &isDir) && isDir.boolValue
            
            // Use WebContent folder if it exists, otherwise use bundle root
            let servingURL = webContentExists ? webContentURL : resourceURL
            let handler = AppBundleURLSchemeHandler(webContentBundleURL: servingURL)
            config.setURLSchemeHandler(handler, forURLScheme: scheme)
            context.coordinator.schemeHandler = handler
            
            print("WebView: Serving from \(webContentExists ? "WebContent folder" : "bundle root"): \(servingURL.path)")
        }

        // Add message handler
        userContentController.add(context.coordinator, name: "native")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        context.coordinator.webViewRef = webView
        
        // Enable scrolling - CRITICAL FOR SCROLLING TO WORK
        webView.scrollView.isScrollEnabled = true
        webView.scrollView.bounces = true
        webView.scrollView.alwaysBounceVertical = true
        webView.scrollView.showsVerticalScrollIndicator = true

        // Load the root page using our custom scheme
        if let url = URL(string: "\(scheme)://index.html") {
            webView.load(URLRequest(url: url))
            print("WebView: Loading URL: \(url)")
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: WebView
        var schemeHandler: AppBundleURLSchemeHandler?
        weak var webViewRef: WKWebView?

        init(_ parent: WebView) {
            self.parent = parent
        }

        private func writeDebug(_ message: String) {
            let fm = FileManager.default
            if let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
                let file = docs.appendingPathComponent("webview_debug.txt")
                let ts = ISO8601DateFormatter().string(from: Date())
                let line = "[\(ts)] \(message)\n"
                if let data = line.data(using: .utf8) {
                    if fm.fileExists(atPath: file.path) {
                        if let fh = try? FileHandle(forWritingTo: file) {
                            fh.seekToEndOfFile()
                            fh.write(data)
                            try? fh.close()
                        }
                    } else {
                        try? data.write(to: file)
                    }
                }
            }
        }

        // MARK: - Script message handler
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            let msg = "Received JS message: \(message.name) -> \(message.body)"
            print(msg)
            writeDebug(msg)
            // Optionally write to a file in app container for persistent inspection (omitted here)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            // Open external http(s) links in the system browser
            if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                #if canImport(UIKit)
                UIApplication.shared.open(url)
                #elseif canImport(AppKit)
                NSWorkspace.shared.open(url)
                #endif
                decisionHandler(.cancel)
                return
            }

            // Let WKWebView handle other requests (our custom scheme will be served by the handler)
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            let msg = "WebView navigation failed: \(error.localizedDescription)"
            print(msg)
            writeDebug(msg)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let js = "if (navigator.serviceWorker) { navigator.serviceWorker.getRegistrations().then(r => r.forEach(reg => reg.unregister())); }"
            webView.evaluateJavaScript(js, completionHandler: nil)

            webView.evaluateJavaScript("document.readyState") { result, error in
                if let err = error {
                    let msg = "WebView JS readyState error: \(err)"
                    print(msg)
                    self.writeDebug(msg)
                } else {
                    let msg = "WebView document.readyState: \(String(describing: result))"
                    print(msg)
                    self.writeDebug(msg)
                }
            }

            webView.evaluateJavaScript("document.documentElement ? document.documentElement.outerHTML.length : 0") { result, error in
                if let err = error {
                    let msg = "WebView JS htmlLength error: \(err)"
                    print(msg)
                    self.writeDebug(msg)
                } else if let len = result as? Int {
                    let msg = "WebView document HTML length: \(len)"
                    print(msg)
                    self.writeDebug(msg)
                } else {
                    let msg = "WebView document HTML length: unknown: \(String(describing: result))"
                    print(msg)
                    self.writeDebug(msg)
                }
            }
        }
    }
}
