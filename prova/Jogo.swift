// jogo de mentira da prova: escreve o que recebeu e fecha sozinho
import AppKit
let e = ProcessInfo.processInfo.environment; let f = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("recebeu.txt")
try! "chave \(e["LAUNCHER_CHAVE"] ?? "-")\nnome \(e["LAUNCHER_NOME"] ?? "-")\nargs \(CommandLine.arguments.dropFirst().joined(separator: " "))\n".write(to: f, atomically: true, encoding: .utf8)
NSApplication.shared.setActivationPolicy(.regular); DispatchQueue.main.asyncAfter(deadline: .now()+4) { NSApplication.shared.terminate(nil) }; NSApplication.shared.run()
