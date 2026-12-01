import CoreNFC
import WebKit

// WebKit has no Web NFC, so this script provides the part of `NDEFReader` the web app uses, backed by Core NFC.
// Unlike in Chrome, `scan()` settles only once a tag is read, as the system sheet can be cancelled before that and nothing else would tell the page.
let nfcScript = WKUserScript(source: """
(() => {
  const requests = new Map()
  let nextId = 1

  const post = (body) => window.webkit.messageHandlers.nfc.postMessage(body)
  const abortError = () => new DOMException('The NFC operation was aborted.', 'AbortError')

  const request = (type, signal, reader, body) =>
    new Promise((resolve, reject) => {
      if (signal?.aborted) return reject(abortError())
      const id = nextId++
      requests.set(id, { reader, reject, resolve })
      // also posted once the request settled, as the system sheet stays open for a write until the page is done
      signal?.addEventListener('abort', () => {
        post({ id, type: 'abort' })
        if (requests.delete(id)) reject(abortError())
      }, { once: true })
      post({ ...body, id, type })
    })

  class NDEFReader {
    constructor() {
      this.onreading = null
      this.onreadingerror = null
    }

    scan(options) {
      return request('scan', options?.signal, this)
    }

    // Only URL records are needed so far, other record types would need their own NDEF payload in `NfcBridge`.
    write(message, options) {
      const records = message?.records
      if (!records?.length || !records.every((record) => record.recordType === 'url' && typeof record.data === 'string')) {
        return Promise.reject(new DOMException('Only URL records can be written.', 'NotSupportedError'))
      }
      return request('write', options?.signal, this, { urls: records.map((record) => record.data) })
    }
  }
  window.NDEFReader = NDEFReader

  // WebKit rejects the unknown permission name, while Core NFC needs no permission beyond its system sheet.
  if (window.Permissions) {
    const query = Permissions.prototype.query
    Permissions.prototype.query = function (descriptor) {
      return descriptor?.name === 'nfc'
        ? Promise.resolve({ name: 'nfc', onchange: null, state: 'granted' })
        : query.call(this, descriptor)
    }
  }

  window.addEventListener('nfc-result', ({ detail }) => {
    const { id, message, name, serialNumber, type } = JSON.parse(detail)
    const request = requests.get(id)
    if (!request) return
    requests.delete(id)

    if (type === 'reading') {
      request.reader.onreading?.({ message: { records: [] }, serialNumber })
      request.resolve()
    } else if (type === 'resolve') {
      request.resolve()
    } else {
      request.reject(new DOMException(message, name))
    }
  })
})()
""", injectionTime: .atDocumentStart, forMainFrameOnly: true)

// Formats a tag identifier like Chrome's `NDEFReadingEvent.serialNumber`, so a tag written on one platform verifies on the other.
func nfcSerialNumber(_ identifier: Data) -> String {
    identifier.map { String(format: "%02x", $0) }.joined(separator: ":")
}

// Answers the requests of `nfcScript` from one system sheet, which keeps a tag read by `scan()` connected for the `write()` that follows.
// Only MIFARE tags, which include the common NTAG stickers, are read, as other tag types report their identifiers differently than Android.
final class NfcBridge: NSObject, NFCTagReaderSessionDelegate {
    private let dispatch: (String) -> Void
    private var session: NFCTagReaderSession?
    private var tag: NFCMiFareTag?
    private var scanId: Int?
    private var write: (id: Int, message: NFCNDEFMessage)?
    private var isWriting = false
    // Also restored once a supported tag connects, replacing a hint about a tag that was not.
    private let holdMessage = NSLocalizedString("Hold your iPhone near the NFC tag.", comment: "Shown in the system sheet while waiting for an NFC tag")

    init(dispatch: @escaping (String) -> Void) {
        self.dispatch = dispatch
        super.init()
    }

    func handle(_ body: Any) {
        guard let body = body as? [String: Any],
              let id = (body["id"] as? NSNumber)?.intValue,
              let type = body["type"] as? String else { return }

        switch type {
        case "scan":
            scanId = id
            // A tag kept connected from an earlier scan is not detected again.
            if tag == nil {
                begin()
            } else {
                sendReading()
            }
        case "write":
            let payloads = (body["urls"] as? [String] ?? []).map { URL(string: $0).flatMap(NFCNDEFPayload.wellKnownTypeURIPayload(url:)) }
            guard !payloads.isEmpty, !payloads.contains(where: { $0 == nil }) else {
                reject(id, name: "SyntaxError", message: "The URL records could not be encoded.")
                return
            }
            write = (id, NFCNDEFMessage(records: payloads.compactMap { $0 }))
            if tag == nil {
                begin()
            } else {
                performWrite()
            }
        case "abort":
            if id == scanId {
                scanId = nil
            }
            if id == write?.id && !isWriting {
                write = nil
            }
            if let session, scanId == nil, write == nil, !isWriting {
                end(session)
            }
        default:
            return
        }
    }

    private func begin() {
        guard session == nil else { return }
        session = NFCTagReaderSession(pollingOption: .iso14443, delegate: self, queue: .main)
        session?.alertMessage = holdMessage
        session?.begin()
    }

    private func performWrite() {
        guard let session, let tag, let write, !isWriting else { return }
        isWriting = true
        tag.queryNDEFStatus { [weak self] status, _, error in
            guard let self, session === self.session else { return }
            if let error {
                return self.finishWrite(write.id, session: session, error: ("NetworkError", error.localizedDescription))
            }
            switch status {
            case .readWrite:
                tag.writeNDEF(write.message) { [weak self] error in
                    guard let self, session === self.session else { return }
                    self.finishWrite(write.id, session: session, error: error.map { (name: "NetworkError", message: $0.localizedDescription) })
                }
            case .readOnly:
                self.finishWrite(write.id, session: session, error: ("NotAllowedError", "The NFC tag is read-only."))
            default:
                self.finishWrite(write.id, session: session, error: ("NotSupportedError", "The NFC tag does not support NDEF."))
            }
        }
    }

    private func finishWrite(_ id: Int, session: NFCTagReaderSession, error: (name: String, message: String)?) {
        write = nil
        if let error {
            reject(id, name: error.name, message: error.message)
            end(session, errorMessage: NSLocalizedString("Writing to the NFC tag failed.", comment: "Shown in the system sheet when an NFC tag could not be written"))
        } else {
            send(["id": id, "type": "resolve"])
            session.alertMessage = NSLocalizedString("Written to the NFC tag.", comment: "Shown in the system sheet after an NFC tag was written")
            end(session)
        }
    }

    private func detach(rejectingWith name: String, message: String) {
        for id in [scanId, write?.id].compactMap({ $0 }) {
            reject(id, name: name, message: message)
        }
        session = nil
        tag = nil
        scanId = nil
        write = nil
        isWriting = false
    }

    private func end(_ session: NFCTagReaderSession, errorMessage: String? = nil) {
        detach(rejectingWith: "AbortError", message: "The NFC session ended.")
        if let errorMessage {
            session.invalidate(errorMessage: errorMessage)
        } else {
            session.invalidate()
        }
    }

    private func reject(_ id: Int, name: String, message: String) {
        send(["id": id, "message": message, "name": name, "type": "error"])
    }

    private func send(_ payload: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else { return }
        dispatch(json)
    }

    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        // Sessions ended by `end` are already detached.
        guard session === self.session else { return }
        let code = (error as? NFCReaderError)?.code
        let name = code == .readerSessionInvalidationErrorUserCanceled || code == .readerSessionInvalidationErrorSessionTimeout ? "AbortError" : "NotReadableError"
        detach(rejectingWith: name, message: error.localizedDescription)
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        guard tags.count == 1 else {
            session.alertMessage = NSLocalizedString("More than one NFC tag was found. Hold your iPhone near only one.", comment: "Shown in the system sheet when several NFC tags are in range")
            session.restartPolling()
            return
        }
        guard let detected = tags.first, case let .miFare(tag) = detected else {
            session.alertMessage = NSLocalizedString("This NFC tag is not supported. Try an NTAG sticker.", comment: "Shown in the system sheet when an NFC tag is not a MIFARE tag")
            session.restartPolling()
            return
        }
        session.connect(to: detected) { [weak self] error in
            guard let self, session === self.session else { return }
            if error != nil {
                session.restartPolling()
                return
            }
            self.tag = tag
            session.alertMessage = holdMessage
            self.sendReading()
            self.performWrite()
        }
    }

    private func sendReading() {
        guard let tag, let id = scanId else { return }
        scanId = nil
        send(["id": id, "serialNumber": nfcSerialNumber(tag.identifier), "type": "reading"])
    }
}
