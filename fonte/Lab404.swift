// Lab 404 pra Mac. Este programa só confere, baixa e abre: a tela (tela/index.html) chega por atualização, igual ao jogo. É o irmão do Lab404.cs (Windows), com as mesmas regras:
// lista de arquivos assinada, só https, não segue redirecionamento, não escreve fora das pastas dele e não roda nada que não esteja na lista.
import AppKit
import Compression
import CryptoKit
import Security
import WebKit

struct Falha: Error, CustomStringConvertible { let description: String; init(_ s: String) { description = s } }
let args = Array(CommandLine.arguments.dropFirst())
func arg(_ n: String) -> String? { args.firstIndex(of: n).flatMap { $0+1 < args.count ? args[$0+1] : nil } }
let fm = FileManager.default
let app = Bundle.main.bundleURL.standardizedFileURL
let raiz = URL(fileURLWithPath: arg("-raiz") ?? fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Lab404").path, isDirectory: true).standardizedFileURL
let fonte = arg("-fonte") ?? "https://gabrielknsh.github.io"
let PROGRAMA = "Lab404.app/"
func pasta(_ n: String) -> URL { raiz.appendingPathComponent(n) }
func perto(_ u: URL) -> Bool { u.host == "127.0.0.1" || u.host == "localhost" }

let filaLog = DispatchQueue(label: "log")
func log(_ s: String) {
    filaLog.sync {
        let f = pasta("launcher.log"); try? fm.createDirectory(at: raiz, withIntermediateDirectories: true); let d = DateFormatter(); d.locale = Locale(identifier: "en_US_POSIX"); d.dateFormat = "yyyy-MM-dd HH:mm:ss "
        if let t = try? fm.attributesOfItem(atPath: f.path)[.size] as? Int, t > 200_000 { try? fm.removeItem(at: f) }
        if !fm.fileExists(atPath: f.path) { fm.createFile(atPath: f.path, contents: nil, attributes: [.posixPermissions: 0o600]) }
        if let h = try? FileHandle(forWritingTo: f) { h.seekToEndOfFile(); h.write((d.string(from: Date())+s.replacingOccurrences(of: "\n", with: " ")+"\n").data(using: .utf8)!); try? h.close() }
    }
}

// ---- lista assinada: "sha256 tamanho caminho" por linha
struct Item { let sha: String, tam: Int64, rel: String; var executa: Bool { rel.contains("/Contents/MacOS/") } }
struct Manifesto {
    var versao = 0, itens: [Item] = []; let cru: Data
    init(_ b: Data) throws {
        cru = b; guard let t = String(data: b, encoding: .utf8) else { throw Falha("lista ilegível") }; let l = t.components(separatedBy: "\n"); guard l[0] == "lab404-mac 1" else { throw Falha("lista de versão desconhecida") }
        for s in l.dropFirst() where !s.isEmpty {
            let p = s.split(separator: " ", maxSplits: 2).map(String.init)
            if p[0] == "versao", p.count == 2 { versao = Int(p[1]) ?? 0 } else if p[0] == "data" { continue } else if p.count == 3, p[0].count == 64, p[0].allSatisfy({ $0.isHexDigit }), let n = Int64(p[1]), n >= 0 { itens.append(Item(sha: p[0], tam: n, rel: p[2])) } else { throw Falha("linha estranha na lista") }
        }
        guard versao > 0, !itens.isEmpty else { throw Falha("lista vazia") }
    }
}

final class Infla {   // abre o .gz aos poucos, sem nunca passar do tamanho prometido
    private let p = UnsafeMutablePointer<compression_stream>.allocate(capacity: 1), saida = UnsafeMutablePointer<UInt8>.allocate(capacity: 65536); private var cab = Data(), dentro = false; private(set) var acabou = false
    init() throws { guard compression_stream_init(p, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else { throw Falha("sem descompressor") } }
    deinit { compression_stream_destroy(p); p.deallocate(); saida.deallocate() }
    func anda(_ d: Data, _ solta: (Data) throws -> Void) throws {
        if acabou { return }; var d = d; if !dentro { cab.append(d); if cab.count < 10 { return }; guard cab[0] == 0x1f, cab[1] == 0x8b, cab[2] == 8, cab[3] == 0 else { throw Falha("não é um .gz") }; d = Data(cab.dropFirst(10)); dentro = true }
        if d.isEmpty { return }
        try d.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            p.pointee.src_ptr = b.bindMemory(to: UInt8.self).baseAddress!; p.pointee.src_size = b.count
            while true {
                p.pointee.dst_ptr = saida; p.pointee.dst_size = 65536; let r = compression_stream_process(p, 0); guard r != COMPRESSION_STATUS_ERROR else { throw Falha("arquivo estragado no caminho") }
                let n = 65536-p.pointee.dst_size; if n > 0 { try solta(Data(bytes: saida, count: n)) }; if r == COMPRESSION_STATUS_END { acabou = true; return }; if p.pointee.src_size == 0 && p.pointee.dst_size > 0 { return }
            }
        }
    }
}

final class Rede: NSObject, URLSessionDataDelegate {   // um pedido por vez, sem cookie, sem cache, sem redirecionamento
    private var recebe: ((Data) throws -> Void)?, erro: Error?, http = 0; private let fim = DispatchSemaphore(value: 0), vez = NSLock(); private var s: URLSession!
    override init() { super.init(); let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 30; c.httpCookieAcceptPolicy = .never; c.requestCachePolicy = .reloadIgnoringLocalCacheData; c.urlCache = nil; s = URLSession(configuration: c, delegate: self, delegateQueue: nil) }
    @discardableResult func pede(_ r: URLRequest, _ f: @escaping (Data) throws -> Void) throws -> Int {
        vez.lock(); defer { vez.unlock() }; guard let u = r.url, u.scheme == "https" || (u.scheme == "http" && perto(u)) else { throw Falha("a fonte precisa ser https") }
        recebe = f; erro = nil; http = 0; s.dataTask(with: r).resume(); fim.wait(); recebe = nil; if let e = erro { throw e }; return http
    }
    func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive r: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) { http = (r as? HTTPURLResponse)?.statusCode ?? 0; completionHandler(.allow) }
    func urlSession(_ s: URLSession, dataTask t: URLSessionDataTask, didReceive d: Data) { guard erro == nil else { return }; do { try recebe?(d) } catch { erro = error; t.cancel() } }
    func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError e: Error?) { if erro == nil { erro = e }; fim.signal() }
    func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

func sha(_ f: URL) -> String? {
    guard let h = try? FileHandle(forReadingFrom: f) else { return nil }; defer { try? h.close() }; var s = SHA256()
    while true { let d = autoreleasepool { h.readData(ofLength: 1<<20) }; if d.isEmpty { break }; s.update(data: d) }; return s.finalize().map { String(format: "%02x", $0) }.joined()
}

final class Atualizador {
    let rede = Rede(); var novo: Manifesto!; var instalado: URL { pasta("instalado.txt") }; var cache: URL { pasta("cache") }
    func alvo(_ rel: String) throws -> URL {   // nunca escreve fora das pastas do launcher, mesmo que a lista mande
        let p = rel.components(separatedBy: "/"); guard p.count >= 2, !p.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." || $0.contains("\\") || $0.contains("\0") }) else { throw Falha("caminho recusado: "+rel) }
        if rel.hasPrefix(PROGRAMA) { return app.appendingPathComponent(p.dropFirst().joined(separator: "/")) }; guard p[0] == "tela" || p[0] == "jogos" else { throw Falha("caminho recusado: "+rel) }; return pasta(rel)
    }
    func igual(_ f: URL, _ i: Item, x: Bool = true) -> Bool {
        guard let a = try? fm.attributesOfItem(atPath: f.path), a[.type] as? FileAttributeType == .typeRegular, (a[.size] as? NSNumber)?.int64Value == i.tam, !x || !i.executa || fm.isExecutableFile(atPath: f.path) else { return false }; return sha(f) == i.sha
    }
    func versaoInstalada() -> Int { (try? Manifesto(Data(contentsOf: instalado)))?.versao ?? 0 }
    func url(_ rel: String) throws -> URL { guard let u = URL(string: fonte.trimmingCharacters(in: CharacterSet(charactersIn: "/"))+"/"+rel) else { throw Falha("fonte inválida") }; return u }
    func falta() throws -> [Item] {   // confere assinatura e versão e devolve o que está diferente
        var t = Data(); var r = URLRequest(url: try url("versao_mac.txt")); r.setValue("no-cache", forHTTPHeaderField: "Cache-Control"); r.setValue("launcher", forHTTPHeaderField: "User-Agent")
        let h = try rede.pede(r) { t.append($0); if t.count > 4<<20 { throw Falha("lista grande demais") } }; guard h == 200 else { throw Falha("a lista respondeu \(h)") }
        guard let k = t.firstIndex(of: 10), let a = Data(base64Encoded: t[..<k]) else { throw Falha("lista de versão desconhecida") }; let b = Data(t[(k+1)...])
        var e: Unmanaged<CFError>?; guard let c = SecKeyCreateWithData(Data(base64Encoded: CHAVE)! as CFData, [kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPublic] as CFDictionary, &e) else { throw Falha("chave ilegível") }
        guard SecKeyVerifySignature(c, .rsaSignatureMessagePKCS1v15SHA256, b as CFData, a as CFData, &e) else { throw Falha("assinatura não confere") }
        let m = try Manifesto(b); for i in m.itens { _ = try alvo(i.rel) }; guard m.versao >= versaoInstalada() else { throw Falha("a fonte está com versão mais velha que a instalada") }
        novo = m; return try m.itens.filter { !igual(try alvo($0.rel), $0) }
    }
    func baixar(_ l: [Item], _ anda: @escaping (Int64, Int64) -> Void) throws {
        try fm.createDirectory(at: cache, withIntermediateDirectories: true); let total = l.reduce(0) { $0+$1.tam }; var feito: Int64 = 0
        for i in l {
            let c = cache.appendingPathComponent(i.sha); if igual(c, i, x: false) { feito += i.tam; anda(feito, total); continue }   // o que já baixou antes de cair a internet não baixa de novo
            for vez in 0... {
                let antes = feito
                do {
                    try? fm.removeItem(at: c); guard fm.createFile(atPath: c.path, contents: nil) else { throw Falha("não consegui gravar no disco") }; let o = try FileHandle(forWritingTo: c); defer { try? o.close() }
                    let z = try Infla(); var t: Int64 = 0; var r = URLRequest(url: try url("arquivos/"+i.sha+".gz")); r.setValue("identity", forHTTPHeaderField: "Accept-Encoding"); r.setValue("launcher", forHTTPHeaderField: "User-Agent")
                    let h = try rede.pede(r) { d in try z.anda(d) { s in t += Int64(s.count); if t > i.tam { throw Falha("arquivo maior que o esperado: "+i.rel) }; try o.write(contentsOf: s); feito += Int64(s.count); anda(feito, total) } }
                    guard h == 200 else { throw Falha("\(i.rel) respondeu \(h)") }; guard igual(c, i, x: false) else { throw Falha("arquivo chegou estragado: "+i.rel) }; break
                } catch { feito = antes; try? fm.removeItem(at: c); if vez >= 2 { throw error }; log("tentando de novo \(i.rel): \(error)"); Thread.sleep(forTimeInterval: Double(vez+1)) }
            }
        }
    }
    private func poe(_ de: URL, _ para: URL, _ i: Item) throws {   // grava do lado e troca de uma vez: um programa aberto nunca vê arquivo pela metade
        try fm.createDirectory(at: para.deletingLastPathComponent(), withIntermediateDirectories: true); let t = para.appendingPathExtension("novo"); try? fm.removeItem(at: t); try fm.copyItem(at: de, to: t)
        try fm.setAttributes([.posixPermissions: i.executa ? 0o755 : 0o644], ofItemAtPath: t.path); guard rename(t.path, para.path) == 0 else { throw Falha("não consegui trocar "+i.rel) }
    }
    func aplicar(_ l: [Item]) throws { for i in l { try poe(cache.appendingPathComponent(i.sha), try alvo(i.rel), i); log("trocou "+i.rel) } }
    func trocaPrograma() throws {   // monta o app novo inteiro do lado, confere a assinatura dele e só então troca
        let n = cache.appendingPathComponent("Lab404.app"), v = cache.appendingPathComponent("velho.app"); try? fm.removeItem(at: n); try? fm.removeItem(at: v)
        for i in novo.itens where i.rel.hasPrefix(PROGRAMA) { let a = try alvo(i.rel); try poe(igual(a, i) ? a : cache.appendingPathComponent(i.sha), n.appendingPathComponent(String(i.rel.dropFirst(PROGRAMA.count))), i) }
        var c: SecStaticCode?; guard SecStaticCodeCreateWithPath(n as CFURL, [], &c) == errSecSuccess, let c = c, SecStaticCodeCheckValidity(c, SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate), nil) == errSecSuccess else { throw Falha("o launcher novo não passou na conferência da Apple") }
        try fm.moveItem(at: app, to: v); do { try fm.moveItem(at: n, to: app) } catch { try? fm.moveItem(at: v, to: app); throw error }; log("trocou o launcher")
    }
    func fechar() throws {   // tudo no lugar: apaga o que saiu nesta versão e esvazia o cache
        if let a = try? Manifesto(Data(contentsOf: instalado)) { let fica = Set(novo.itens.map(\.rel)); for i in a.itens where !fica.contains(i.rel) && !i.rel.hasPrefix(PROGRAMA) { if let f = try? alvo(i.rel) { try? fm.removeItem(at: f); log("tirou "+i.rel) } } }
        try novo.cru.write(to: instalado, options: .atomic); for f in (try? fm.contentsOfDirectory(at: cache, includingPropertiesForKeys: nil)) ?? [] { try? fm.removeItem(at: f) }
    }
    func aberto() -> NSRunningApplication? { let j = pasta("jogos").resolvingSymlinksInPath().path+"/"; return NSWorkspace.shared.runningApplications.first { !$0.isTerminated && ($0.bundleURL?.resolvingSymlinksInPath().path.hasPrefix(j) ?? false) } }
}

func abreApp(_ u: URL, _ a: [String], _ env: [String: String] = [:], nova: Bool = false, _ fim: @escaping (NSRunningApplication?, Error?) -> Void) {
    let c = NSWorkspace.OpenConfiguration(); c.arguments = a; c.environment = env; c.activates = true; c.createsNewApplicationInstance = nova; NSWorkspace.shared.openApplication(at: u, configuration: c) { p, e in DispatchQueue.main.async { fim(p, e) } }
}

// ---- primeira vez: o app baixado se muda pra Aplicativos, senão o macOS roda ele de uma cópia só de leitura e nada se atualiza
func instala() -> URL? {
    if arg("-raiz") != nil || arg("-fonte") != nil || arg("-foto") != nil { return nil }; let casas = [URL(fileURLWithPath: "/Applications"), fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
    let onde = app.deletingLastPathComponent().resolvingSymlinksInPath().path; if casas.contains(where: { $0.resolvingSymlinksInPath().path == onde }) { return nil }
    for c in casas { let d = c.appendingPathComponent("Lab 404.app"); if fm.fileExists(atPath: d.path) { return d } }
    for c in casas {
        let d = c.appendingPathComponent("Lab 404.app"), t = c.appendingPathComponent(".Lab404-\(getpid()).app"); do {
            try fm.createDirectory(at: c, withIntermediateDirectories: true); try fm.copyItem(at: app, to: t)
            removexattr(t.path, "com.apple.quarantine", XATTR_NOFOLLOW); for case let f as URL in fm.enumerator(at: t, includingPropertiesForKeys: nil)! { removexattr(f.path, "com.apple.quarantine", XATTR_NOFOLLOW) }   // a pessoa já autorizou este app pra ele estar rodando
            try fm.moveItem(at: t, to: d); log("instalado em "+d.path); return d
        } catch { try? fm.removeItem(at: t); log("não instalou em \(c.path): \(error.localizedDescription)") }
    }
    return nil
}

final class Tela: NSObject, WKURLSchemeHandler {   // serve a tela de uma cópia na memória: a atualização troca os arquivos sem atrapalhar. Tela quebrada: usa a que veio dentro do app
    private var a: [String: Data] = [:]; var embutida = false; var capas: [String: Data] = [:]   // capas = imagens dos vídeos do canal, só na memória
    func canal() -> String? { let c = a["canal.txt"].flatMap { String(data: $0, encoding: .utf8) }?.trimmingCharacters(in: CharacterSet(charactersIn: "\u{FEFF} \r\n")) ?? ""; return c.range(of: "^UC[A-Za-z0-9_-]{22}$", options: .regularExpression) != nil ? c : nil }
    func carrega(embutida e: Bool) {
        embutida = e; let d = e ? Bundle.main.resourceURL!.appendingPathComponent("tela") : pasta("tela"); a = [:]; for f in (try? fm.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)) ?? [] { a[f.lastPathComponent] = try? Data(contentsOf: f) }; if !e && (a["index.html"] == nil || a["jogos.json"] == nil) { carrega(embutida: true) }
    }
    func config() -> (url: String, chave: String)? {
        guard let t = a["conta.txt"].flatMap({ String(data: $0, encoding: .utf8) }) else { return nil }; let l = t.trimmingCharacters(in: CharacterSet(charactersIn: "\u{FEFF} \r\n")).components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard l.count >= 2, let u = URL(string: l[0]), u.scheme == "https" || perto(u), !l[1].hasPrefix("sb_secret_") else { log("CONTA endereço ou chave recusados"); return nil }; return (l[0].trimmingCharacters(in: CharacterSet(charactersIn: "/")), l[1])
    }
    func webView(_ w: WKWebView, start t: WKURLSchemeTask) {
        let u = t.request.url!, n = u.lastPathComponent, tipos = ["html": "text/html", "css": "text/css", "js": "text/javascript", "json": "application/json", "png": "image/png", "jpg": "image/jpeg"]
        guard u.host == "tela", let d = a[n] ?? capas[n], let m = tipos[u.pathExtension] else { t.didFailWithError(URLError(.fileDoesNotExist)); return }
        t.didReceive(HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": m+(m.hasPrefix("text") || m.hasSuffix("json") ? "; charset=utf-8" : ""), "Content-Length": String(d.count), "Cache-Control": "no-store"])!); t.didReceive(d); t.didFinish()
    }
    func webView(_ w: WKWebView, stop t: WKURLSchemeTask) {}
}

final class Programa: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKScriptMessageHandlerWithReply {
    let at = Atualizador(), tela = Tela(), redeConta = Rede(), filaConta = DispatchQueue(label: "conta"), trabalho = DispatchQueue(label: "trabalho"); var jan: NSWindow!, web: WKWebView!, mexendo = false, pronta = false, esperando = false, trava: Int32 = -1, carga = 0
    var est: [String: Any] = ["status": "Conferindo", "botao": "JOGAR", "pode": false, "ocupado": false, "problema": false, "progresso": 0.0, "versao": "", "aberto": false]
    func por(_ e: [String: Any]) { est.merge(e) { $1 }; guard pronta, let d = try? JSONSerialization.data(withJSONObject: e) else { return }; web.evaluateJavaScript("window.recebe(\(String(data: d, encoding: .utf8)!))", completionHandler: nil) }
    func sai(_ c: Int32) { filaLog.sync {}; exit(c) }

    func applicationDidFinishLaunching(_ n: Notification) {
        if let d = instala() { abreApp(d, [], nova: true) { _, e in if let e = e { log("ERRO ao passar pro instalado: \(e)") }; self.sai(e == nil ? 0 : 1) }; return }
        try? fm.createDirectory(at: raiz, withIntermediateDirectories: true); trava = open(pasta("trava").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600); var meu = false; for _ in 0..<40 { if flock(trava, LOCK_EX | LOCK_NB) == 0 { meu = true; break }; usleep(100_000) }
        if !meu { NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "").first { $0.processIdentifier != getpid() }?.activate(options: [.activateAllWindows]); sai(0) }
        if args.contains("-so-atualiza") { NSApp.setActivationPolicy(.prohibited); atualiza { self.sai($0 ? 0 : 1) }; return }
        menu(); tela.carrega(embutida: false); abre(); ver(); Timer.scheduledTimer(withTimeInterval: 600, repeats: true) { _ in self.ver() }
    }
    func menu() {
        let m = NSMenu(); func sub(_ t: String, _ i: [(String, Selector?, String)]) { let s = NSMenu(title: t); for (n, a, k) in i { s.addItem(n == "-" ? .separator() : NSMenuItem(title: n, action: a, keyEquivalent: k)) }; let x = NSMenuItem(); x.submenu = s; m.addItem(x) }
        sub("Lab 404", [("Ocultar Lab 404", #selector(NSApplication.hide(_:)), "h"), ("-", nil, ""), ("Sair do Lab 404", #selector(NSApplication.terminate(_:)), "q")])
        sub("Editar", [("Desfazer", Selector(("undo:")), "z"), ("-", nil, ""), ("Recortar", #selector(NSText.cut(_:)), "x"), ("Copiar", #selector(NSText.copy(_:)), "c"), ("Colar", #selector(NSText.paste(_:)), "v"), ("Selecionar tudo", #selector(NSText.selectAll(_:)), "a")])
        sub("Janela", [("Minimizar", #selector(NSWindow.performMiniaturize(_:)), "m"), ("Fechar", #selector(NSWindow.performClose(_:)), "w")]); NSApp.mainMenu = m
    }
    func abre() {
        let c = WKWebViewConfiguration(); c.websiteDataStore = .nonPersistent(); c.setURLSchemeHandler(tela, forURLScheme: "lab"); c.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "lab"); let v = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1280, height: 800), e = min(1.25, min(v.width*0.86/1280, v.height*0.86/720))
        jan = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280*e, height: 720*e), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false); jan.title = "Lab 404"; jan.titleVisibility = .hidden; jan.titlebarAppearsTransparent = true; jan.isReleasedWhenClosed = false; jan.contentAspectRatio = NSSize(width: 1280, height: 720); jan.contentMinSize = NSSize(width: 800, height: 450)
        jan.backgroundColor = NSColor(red: 0.035, green: 0.059, blue: 0.169, alpha: 1); jan.appearance = NSAppearance(named: .darkAqua); jan.collectionBehavior = [.fullScreenNone]; jan.delegate = self
        web = WKWebView(frame: jan.contentView!.bounds, configuration: c); web.autoresizingMask = [.width, .height]; web.navigationDelegate = self; web.allowsLinkPreview = false; web.setValue(false, forKey: "drawsBackground"); jan.contentView!.addSubview(web); jan.center(); jan.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); poe()
    }
    func poe() {
        pronta = false; carga += 1; let k = carga; web.load(URLRequest(url: URL(string: "lab://tela/index.html")!)); DispatchQueue.main.asyncAfter(deadline: .now()+10) { if k == self.carga && !self.pronta && !self.tela.embutida { log("TELA nova com erro: voltei pra que veio no app"); self.tela.carrega(embutida: true); self.poe() } }
    }
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler d: @escaping (WKNavigationActionPolicy) -> Void) { d(a.request.url?.scheme == "lab" && a.targetFrame?.isMainFrame == true ? .allow : .cancel) }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { log("TELA fechou sozinha: abri de novo"); poe() }
    func windowWillClose(_ n: Notification) { NSApp.terminate(nil) }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows v: Bool) -> Bool { jan?.deminiaturize(nil); jan?.makeKeyAndOrderFront(nil); return true }

    // ---- o que a tela pode pedir
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage, replyHandler r: @escaping (Any?, String?) -> Void) {
        guard m.frameInfo.isMainFrame, m.frameInfo.securityOrigin.protocol == "lab", let d = m.body as? [String: Any], let f = d["faz"] as? String else { r(nil, "recusado"); return }
        switch f {
        case "pronta": pronta = true; r(["estado": est, "temConta": tela.config() != nil, "passe": passe() as Any], nil); prova()
        case "log": log(String((d["texto"] as? String ?? "").prefix(300))); r(nil, nil)
        case "conferir": ver(); r(nil, nil)
        case "arrasta": if let e = NSApp.currentEvent { jan.performDrag(with: e) }; r(nil, nil)
        case "guarda": guarda(d["passe"] as? [String: String]); r(nil, nil)
        case "jogar": jogar(d["app"] as? String ?? "", d["chave"] as? String ?? "", d["nome"] as? String ?? ""); r(nil, nil)
        case "vai":
            guard let c = tela.config(), let rel = d["rel"] as? String, rel.hasPrefix("/auth/v1/") || rel.hasPrefix("/rest/v1/rpc/"), !rel.contains(".."), let u = URL(string: c.url+rel), let b = (d["corpo"] as? String)?.data(using: .utf8) else { r(nil, "recusado"); return }
            var q = URLRequest(url: u); q.httpMethod = "POST"; q.httpBody = b; q.timeoutInterval = 12; q.setValue("application/json", forHTTPHeaderField: "Content-Type"); q.setValue("launcher", forHTTPHeaderField: "User-Agent"); q.setValue(c.chave, forHTTPHeaderField: "apikey"); if let p = d["passe"] as? String { q.setValue("Bearer "+p, forHTTPHeaderField: "Authorization") }
            filaConta.async { var t = Data(), h = 0; do { h = try self.redeConta.pede(q) { t.append($0); if t.count > 1<<20 { throw Falha("resposta grande demais") } } } catch { h = 0 }; let s = String(data: t, encoding: .utf8) ?? ""; DispatchQueue.main.async { r(["http": h, "corpo": s], nil) } }
        // vídeos do canal: as mesmas regras do Videos.cs. O programa monta o endereço; a tela só diz o código do vídeo
        case "videos":
            guard let c = tela.canal() else { r(nil, "sem canal"); return }; busca("https://www.youtube.com/feeds/videos.xml?channel_id="+c, 1<<20) { r($0.flatMap { String(data: $0, encoding: .utf8) }, nil) }
        case "capa":
            guard let i = codigo(d) else { r(nil, "recusado"); return }; let n = "capa_"+i+".jpg"; if tela.capas[n] != nil { r(n, nil); return }; busca("https://i.ytimg.com/vi/"+i+"/mqdefault.jpg", 1<<19) { b in if let b = b { if self.tela.capas.count > 40 { self.tela.capas = [:] }; self.tela.capas[n] = b }; r(b == nil ? nil : n, nil) }
        case "assiste": guard let i = codigo(d), let u = URL(string: "https://www.youtube.com/"+(d["curto"] as? Bool == true ? "shorts/" : "watch?v=")+i) else { r(nil, "recusado"); return }; abreSite(u); r(nil, nil)
        case "inscreve": abreSite(URL(string: "https://www.youtube.com/@HeyKensho?sub_confirmation=1")!); r(nil, nil)
        default: r(nil, "recusado")
        }
    }
    func codigo(_ d: [String: Any]) -> String? { (d["id"] as? String).flatMap { $0.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil && $0.utf8.count == 11 ? $0 : nil } }
    func abreSite(_ u: URL) { if arg("-prova") != nil { log("PROVA abriria "+u.absoluteString) } else { NSWorkspace.shared.open(u) } }
    let redeVideo = Rede(), filaVideo = DispatchQueue(label: "videos")
    func busca(_ e: String, _ max: Int, _ f: @escaping (Data?) -> Void) { var q = URLRequest(url: URL(string: e)!); q.timeoutInterval = 12; q.setValue("launcher", forHTTPHeaderField: "User-Agent"); filaVideo.async { var t = Data(), h = 0; do { h = try self.redeVideo.pede(q) { t.append($0); if t.count > max { throw Falha("resposta grande demais") } } } catch { log("VIDEOS \(error.localizedDescription)"); h = 0 }; DispatchQueue.main.async { f(h == 200 ? t : nil) } } }
    // o passe de entrada fica num arquivo que só este usuário do Mac lê (0600). As Chaves do macOS pediriam a senha da pessoa a cada atualização, porque o app não tem certificado pago
    var arqPasse: URL { pasta("conta.dat") }
    func passe() -> [String: String]? { (try? Data(contentsOf: arqPasse)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: String] } }
    func guarda(_ p: [String: String]?) {
        guard let p = p, let d = try? JSONSerialization.data(withJSONObject: p) else { try? fm.removeItem(at: arqPasse); return }; let t = pasta("conta.novo"); try? fm.removeItem(at: t); if !fm.createFile(atPath: t.path, contents: d, attributes: [.posixPermissions: 0o600]) || rename(t.path, arqPasse.path) != 0 { log("CONTA não guardou o passe") }
    }
    func jogar(_ a: String, _ chave: String, _ nome: String) {
        guard let u = try? at.alvo("jogos/"+a), a.hasSuffix(".app"), a.components(separatedBy: "/").count == 2 else { log("jogo recusado: "+a); return }; if est["problema"] as? Bool == true && !fm.fileExists(atPath: u.path) { ver(); return }; guard est["pode"] as? Bool == true else { return }
        var env: [String: String] = [:]; if !chave.isEmpty { env["LAUNCHER_CHAVE"] = SHA256.hash(data: Data((chave+"|"+a.components(separatedBy: "/")[0]).utf8)).prefix(16).map { String(format: "%02x", $0) }.joined(); env["LAUNCHER_NOME"] = nome }   // a mesma conta do launcher de Windows: a mesma pessoa nos dois
        log("abre "+a); por(["pode": false, "botao": "JOGANDO", "aberto": true])
        abreApp(u, arg("-jogo")?.components(separatedBy: " ") ?? [], env) { p, e in
            guard let p = p else { log("ERRO ao abrir: \(e.map(String.init(describing:)) ?? "?")"); self.por(["problema": true, "status": "Não consegui abrir o jogo", "aberto": false, "pode": true, "botao": "JOGAR"]); return }
            DispatchQueue.main.asyncAfter(deadline: .now()+1.5) { if !p.isTerminated { self.jan.miniaturize(nil) } }; self.espera(p) { log("o jogo fechou"); self.jan.deminiaturize(nil); self.ver() }
        }
    }
    func espera(_ p: NSRunningApplication, _ f: @escaping () -> Void) { Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { t in if p.isTerminated { t.invalidate(); self.por(["aberto": false]); f() } } }
    func esperaFechar() { guard !esperando, let p = at.aberto() else { return }; esperando = true; por(["aberto": true]); espera(p) { self.esperando = false; self.ver() } }

    func ver() { atualiza { _ in } }
    func mb(_ b: Int64) -> String { String(format: b < 10_485_760 ? "%.1f" : "%.0f", Double(b)/1_048_576)+" MB" }
    func atualiza(_ fim: @escaping (Bool) -> Void) {
        if mexendo { fim(true); return }; mexendo = true; let v = at.versaoInstalada(), tem = v > 0; por(["problema": false, "status": "Conferindo", "ocupado": !tem, "progresso": 0.0, "botao": tem ? "JOGAR" : "INSTALANDO", "versao": tem ? "versão \(v)" : ""])
        trabalho.async {
            func na(_ f: @escaping () -> Void) { DispatchQueue.main.async(execute: f) }; func acaba(_ ok: Bool, _ e: [String: Any]) { na { self.mexendo = false; self.por(e.merging(["ocupado": false]) { a, _ in a }); fim(ok) } }
            do {
                let falta = try self.at.falta(), n = self.at.novo!, jogo = falta.filter { $0.rel.hasPrefix("jogos/") }, tela = falta.filter { $0.rel.hasPrefix("tela/") }; var prog = falta.filter { $0.rel.hasPrefix(PROGRAMA) }; if arg("-depois") == String(n.versao) || !fm.isWritableFile(atPath: app.deletingLastPathComponent().path) { if !prog.isEmpty { log("launcher diferente, mas não dá pra trocar agora") }; prog = [] }   // acabou de tentar e não pegou: não fica reabrindo sem parar
                log("versão \(n.versao): \(prog.count+tela.count) do launcher, \(jogo.count) do jogo")
                if !prog.isEmpty || !tela.isEmpty {
                    na { self.por(["status": "Atualizando o launcher"]) }; try self.at.baixar(prog+tela) { _, _ in }; try self.at.aplicar(tela)
                    if !prog.isEmpty {
                        try self.at.trocaPrograma(); log("reabrindo na versão nova"); var a = args; if let k = a.firstIndex(of: "-depois") { a.removeSubrange(k..<min(k+2, a.count)) }
                        na { flock(self.trava, LOCK_UN); abreApp(app, a+["-depois", String(n.versao)], nova: true) { _, e in if let e = e { log("ERRO ao reabrir: \(e)") }; self.sai(e == nil ? 0 : 1) } }; return
                    }
                    na { if self.web != nil { self.tela.carrega(embutida: false); self.poe() } }
                }
                if !jogo.isEmpty {
                    if DispatchQueue.main.sync(execute: { self.at.aberto() != nil }) { acaba(true, ["status": "Versão nova pronta: fecha o jogo pra atualizar", "botao": "JOGANDO", "pode": false]); na { self.esperaFechar() }; return }
                    na { self.por(["pode": false, "ocupado": true, "botao": tem ? "ATUALIZANDO" : "INSTALANDO"]) }; var ult = 0.0
                    try self.at.baixar(jogo) { a, b in let t = ProcessInfo.processInfo.systemUptime; if t-ult < 0.06 && a < b { return }; ult = t; na { self.por(["progresso": b == 0 ? 1.0 : Double(a)/Double(b), "status": "Baixando \(self.mb(a)) de \(self.mb(b))"]) } }
                    na { self.por(["status": "Colocando no lugar"]) }; try self.at.aplicar(jogo)
                }
                try self.at.fechar(); let j = DispatchQueue.main.sync { self.at.aberto() != nil }; acaba(true, ["versao": "versão \(n.versao)", "status": "Tudo atualizado", "pode": !j, "botao": j ? "JOGANDO" : "JOGAR"]); if j { na { self.esperaFechar() } }
            } catch { log("FALHOU \(error is Falha ? String(describing: error) : error.localizedDescription)"); acaba(false, ["problema": true, "status": tem ? "Sem atualização agora, dá pra jogar" : "Não consegui baixar, confere a internet", "pode": true, "botao": tem ? "JOGAR" : "TENTAR DE NOVO"]) }
        }
    }

    // -prova arquivo.js: aperta os botões de verdade (só com fonte neste computador). await foto("nome") grava a tela
    var provando = false
    func prova() {
        guard !provando, let f = arg("-prova"), let u = URL(string: fonte), perto(u), let js = try? String(contentsOfFile: f, encoding: .utf8) else { return }; provando = true
        web.callAsyncJavaScript(js, arguments: [:], in: nil, in: .page) { r in
            switch r { case .success(let v): log("PROVA FIM \(v as? String ?? "")"); case .failure(let e): log("PROVA FALHA no roteiro: \(e)") }
            self.web.takeSnapshot(with: nil) { i, _ in if let i = i, let t = i.tiffRepresentation, let p = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) { try? p.write(to: URL(fileURLWithPath: f+".png")) }; if !args.contains("-fica") { NSApp.terminate(nil) } }
        }
    }
}
