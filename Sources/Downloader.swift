import Foundation
import Combine

final class Downloader: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published var progress: Double = 0
    @Published var active = false
    @Published var savedURL: URL?
    @Published var errorText: String?

    private lazy var session: URLSession = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
    private var dest: URL?

    func start(_ urlString: String, fileName: String) {
        let clean = fileName.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: ":", with: "_")
        guard let u = URL(string: urlString), !urlString.isEmpty else { errorText = "下载地址无效"; return }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("IPAs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        dest = dir.appendingPathComponent(clean)
        progress = 0
        savedURL = nil
        errorText = nil
        active = true
        session.downloadTask(with: u).resume()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let p = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        DispatchQueue.main.async { self.progress = p }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let dest = dest else { return }
        let fm = FileManager.default
        try? fm.removeItem(at: dest)
        do {
            try fm.moveItem(at: location, to: dest)
            DispatchQueue.main.async {
                self.savedURL = dest
                self.active = false
                self.progress = 1
            }
        } catch {
            DispatchQueue.main.async {
                self.errorText = error.localizedDescription
                self.active = false
            }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let e = error {
            DispatchQueue.main.async {
                self.errorText = e.localizedDescription
                self.active = false
            }
        }
    }
}
