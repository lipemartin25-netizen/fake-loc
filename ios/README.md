# iOS e iPadOS (iPad 9ª Geração) — Fake Loc

Este diretório contém o projeto nativo **iOS / iPadOS** do Fake Loc estruturado com **Capacitor 8** + **Swift Package Manager**, configurado para rodar em tela cheia em **iPhone e iPad** (`TARGETED_DEVICE_FAMILY = "1,2"`, iOS/iPadOS 15.0+).

> **Limite funcional essencial da Apple**: O iPadOS/iOS **não permite** que aplicativos comuns substituam o GPS global do aparelho para outros aplicativos (não há equivalente ao *Mock Location* do Android na App Store). O aplicativo executa exclusivamente a **simulação interna** (mapa, joystick, rotas, GPX/JSON e favoritos).

---

## Opção 1 — Instalar no iPad via Safari (PWA, sem precisar de Mac)

A maneira mais direta de testar imediatamente no seu iPad 9ª geração é pela versão Web (`web/`), que já está configurada com `manifest.webmanifest`, ícones Apple Touch e suporte offline:

1. Faça o deploy da pasta `web/` com HTTPS (ex.: Vercel) ou inicie localmente na rede Wi-Fi com:
   ```bash
   bash scripts/serve-ipad.sh
   ```
2. No **Safari do iPad**, acesse o endereço exibido.
3. Toque no botão **Compartilhar** (quadrado com seta para cima) → **Adicionar à Tela de Início**.
4. O Fake Loc aparecerá como aplicativo na tela inicial do iPad.

*(Observação: para Service Worker offline completo no iPadOS, o acesso deve ocorrer por HTTPS confiável, como o domínio da Vercel).*

---

## Opção 2 — Instalar o `.ipa` nativo no iPad 9ª Geração

Como o compilador da Apple (`xcodebuild`) exige macOS, o pacote `.ipa` **não pode** ser compilado diretamente no Linux. Há duas formas de obtê-lo e instalá-lo:

### A) Pelo GitHub Actions + Sideloading (sem precisar ter um Mac)
1. Após o push para o GitHub, o workflow `.github/workflows/ios.yml` compila em `macos-latest` e gera o artefato **`fake-loc-ios-unsigned-ipa`** (`FakeLoc-iOS-unsigned.ipa`).
2. Baixe o `.ipa` não assinado na aba **Actions** do repositório.
3. Para instalar no seu iPad 9ª geração (cabo USB), assine o `.ipa` com sua Apple ID usando **Sideloadly** ou **AltStore** (disponíveis para Windows/macOS).
   - Com Apple ID gratuita, o certificado pessoal vale por 7 dias (renovável).
   - No iPad, autorize o certificado em **Ajustes → Geral → VPN e Gerenciamento de Dispositivo**.

### B) Compilando direto em um Mac com Xcode
```bash
cd web && npm ci && npm run build
cd ../ios && npm ci && npx cap sync ios
npx cap open ios
```
No Xcode:
1. Conecte o iPad 9ª geração via USB.
2. Selecione o projeto `App` → aba **Signing & Capabilities** → selecione sua **Team** (Apple ID).
3. Escolha o seu iPad como destino e clique em **Run (⌘R)** (ou **Product → Archive** para distribuir via TestFlight / App Store com conta Apple Developer paga).
