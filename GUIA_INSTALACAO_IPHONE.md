# Guia Completo: Como Instalar o 360/5s no iPhone

> **Importante:** Este projeto iOS (`360-5s-ios`) foi criado em SwiftUI nativo. Como o seu computador atual corre **Linux (Pop!_OS)**, não é possível compilar diretamente para `.ipa` localmente porque a Apple exige o **Xcode (macOS)**. Abaixo estão **todas as possibilidades possíveis**, desde gratuitas até profissionais.

---

## Tabela Comparativa Rápida

| Método | Precisa de Mac? | Custo | Validade no iPhone | Dificuldade |
|---|---|---|---|---|
| **1. GitHub Actions + Sideloadly / AltStore / SideStore** | Não (usa Linux/Windows) | Grátis | 7 dias (renovável) | Média |
| **2. Xcode direto (cabo USB)** | Sim (Mac próprio ou emprestado) | Grátis | 7 dias (renovável) | Fácil |
| **3. Conta Apple Developer + Xcode / TestFlight** | Sim (ou CI macOS) | \$99/ano | 90 dias (TestFlight) / 1 ano | Fácil |
| **4. App Store (distribuição pública)** | Sim (ou CI macOS) | \$99/ano | Permanente | Média |
| **5. Serviços de Mac na Nuvem (Codemagic / MacinCloud)** | Não | Grátis (com limite) ou pago | 7 dias a 1 ano | Média |
| **6. Ad-Hoc Distribution (link/ficheiro `.ipa`)** | Sim (ou CI macOS) | \$99/ano | 1 ano | Média |
| **7. Apple Configurator / MDM (empresas/equipas)** | Sim | \$99–\$299/ano | 1 ano | Avançada |
| **8. Serviços de assinatura de terceiros (Signulous, etc.)** | Não | ~\$20/ano | ~1 ano | Fácil |
| **9. TrollStore (apenas versões antigas do iOS)** | Não | Grátis | Permanente | Específica |
| **10. AltStore PAL (apenas União Europeia)** | Não | Taxas Apple/loja | Permanente | Média |

---

## Opção 1 — SEM Mac: GitHub Actions + Sideload (Recomendado no Linux)

O projeto já inclui o workflow pronto em `.github/workflows/ios-build.yml`.

### Passo A: Gerar o ficheiro `.ipa` na nuvem (grátis)
1. Crie um repositório no [GitHub](https://github.com) e envie a pasta `360-5s-ios/`:
   ```bash
   cd "360-5s-ios"
   git init
   git add .
   git commit -m "Initial iOS port 360/5s"
   git branch -M main
   git remote add origin https://github.com/SEU_UTILIZADOR/360-5s-ios.git
   git push -u origin main
   ```
2. No GitHub, abra o separador **Actions** → **Build iOS (Unsigned IPA)**.
3. Quando terminar (leva ~3–6 minutos num servidor `macos-14` da própria GitHub), descarregue o artifact **`360-5s-unsigned-ipa`**.
4. Extraia o ficheiro **`360-5s-unsigned.ipa`**.

### Passo B: Assinar e instalar no iPhone
Como o `.ipa` sai *não assinado*, precisa de o assinar com o seu Apple ID gratuito ao instalar:

- **Sideloadly** (Windows / macOS):
  1. Ligue o iPhone por cabo USB ao PC.
  2. Abra o Sideloadly, arraste `360-5s-unsigned.ipa`.
  3. Introduza o seu Apple ID gratuito e clique em **Start**.
  4. No iPhone: vá a **Definições → Geral → Gestão de VPN e Dispositivos**, toque no seu e-mail e escolha **Confiar**.
  5. Ative o **Modo de Programador** em **Definições → Privacidade e Segurança → Modo de Programador** (iOS 16+).
  - *Nota:* Com Apple ID gratuito, a app expira a cada **7 dias** e basta clicar em renovar (ligado por USB ou Wi-Fi).

- **AltStore / SideStore**:
  - Permite instalar `.ipa` e **renovar automaticamente** via Wi-Fi (AltStore precisa do computador na mesma rede; SideStore renova diretamente no iPhone usando WireGuard).

- **No Linux diretamente (ferramentas CLI)**:
  - Pode usar projetos open-source como `AltServer-Linux` + `usbmuxd` ou `zsign` + `ideviceinstaller` (com uma conta Apple Developer ou certificado válido).

---

## Opção 2 — Com Mac (Próprio ou Emprestado) via Xcode (Grátis)

1. Copie a pasta `360-5s-ios/` para o Mac.
2. Instale o **Xcode** (Mac App Store) e o **XcodeGen** (`brew install xcodegen`).
3. No Terminal do Mac:
   ```bash
   cd 360-5s-ios
   xcodegen generate
   open ThreeSixtyFiveS.xcodeproj
   ```
4. No Xcode, selecione o projeto `ThreeSixtyFiveS` → Target `ThreeSixtyFiveS` → **Signing & Capabilities**:
   - Marque **Automatically manage signing**.
   - Em **Team**, adicione o seu **Apple ID** (conta gratuita serve).
   - Se necessário, altere o *Bundle Identifier* para algo único (ex.: `com.seunome.threesixtyfives`).
5. Ligue o iPhone por cabo USB, selecione-o no topo do Xcode e clique em **Run (⌘R)**.
6. No iPhone, confie no perfil em **Definições → Geral → Gestão de VPN e Dispositivos** e ative o **Modo de Programador**.
- **Validade:** 7 dias com conta gratuita (renovável ligando ao Xcode). Sem limite de renovações.

---

## Opção 3 — TestFlight (Melhor para uso contínuo sem renovar a cada 7 dias)

Requer **Apple Developer Program** (\$99/ano).
1. Configure a assinatura com a sua conta paga no Xcode ou num CI macOS (GitHub Actions / Codemagic).
2. Faça upload do *Archive* para o **App Store Connect**.
3. No **TestFlight**, adicione-se como testador interno (até 100 pessoas sem revisão demorada) ou externos (até 10.000 com revisão rápida da Apple).
4. Instale a app **TestFlight** no iPhone e instale o **360/5s** com 1 toque.
- **Vantagens:** Atualiza pelo ar (OTA), não precisa de cabo, sem Modo de Programador, dura **90 dias** por build.

---

## Opção 4 — App Store (Distribuição Pública)

Requer **Apple Developer Program** (\$99/ano).
1. No Xcode / App Store Connect, adicione ícone (1024×1024 PNG sem transparência), capturas de ecrã, política de privacidade e descrição.
2. Submeta para revisão da Apple.
3. Após aprovação, qualquer pessoa com iPhone pode instalar pela App Store — de forma **permanente**.

---

## Opção 5 — Mac na Nuvem (Sem comprar Mac)

Se não quiser usar o GitHub Actions ou precisar de abrir o Xcode graficamente:
- **Codemagic** (freemium: 500 min/mês grátis em macOS) — compila `xcodegen` + `xcodebuild` e pode enviar diretamente para TestFlight/App Store.
- **MacinCloud** ou **MacStadium** — aluguer de um Mac remoto por hora ou mês com Xcode já instalado.

---

## Opção 6 — Ad-Hoc Distribution (Ficheiro `.ipa` para iPhones específicos)

Requer **Apple Developer Program** (\$99/ano).
1. Registe o **UDID** de cada iPhone (até 100 dispositivos por ano) no portal Apple Developer.
2. Gere um *Provisioning Profile* do tipo **Ad Hoc**.
3. Exporte o `.ipa` assinado.
4. Instale via **Diawi**, **Firebase App Distribution**, **Apple Configurator** ou cabo USB (Finder/iTunes/Sideloadly).
- **Validade:** 1 ano.

---

## Opção 7 — Apple Business Manager / MDM (Equipas e Empresas)

Se for para distribuir a uma empresa ou equipa interna:
- Com o **Apple Developer Enterprise Program** (\$299/ano) ou **Custom Apps via Apple Business Manager** (\$99/ano), instala-se silenciosamente em vários iPhones geridos via MDM (Jamf, Kandji, Intune, etc.).

---

## Opção 8 — Assinatura de Terceiros (Sem Mac e sem renovar a cada 7 dias)

Serviços como **Signulous**, **BuildStore** ou certificados pagos de revendedores permitem carregar o ficheiro `360-5s-unsigned.ipa` pelo browser no próprio iPhone e instalar diretamente.
- **Custo típico:** ~\$20/ano por dispositivo.
- **Cuidado:** Escolha apenas serviços reputados; a Apple pode revogar certificados de terceiros inesperadamente.

---

## Opção 9 — TrollStore (Apenas iOS compatíveis — permanente)

Se o seu iPhone estiver numa versão antiga vulnerável ao CoreTrust (por exemplo, iOS 14.0–16.6.1, 16.7 RC ou 17.0 em modelos suportados), o **TrollStore** instala `360-5s-unsigned.ipa` **permanentemente** sem expirar e sem precisar de assinatura.
- **Não funciona** em versões recentes do iOS (17.0.1+, 18+, etc.).

---

## Opção 10 — AltStore PAL / Lojas Alternativas (Apenas União Europeia)

Se residir na **União Europeia** (ao abrigo do *Digital Markets Act*), é possível distribuir apps fora da App Store através de marketplaces autorizados como o **AltStore PAL** (passando pela notarização da Apple e exigindo conta Developer).

---

## Notas Importantes sobre o 360/5s no iOS

- **Identidade Visual:** A secção "Identidade Visual" / explicação dos logotipos **foi removida** conforme solicitado — não existe no código nem nas Definições.
- **Permissões no primeiro uso:** O iPhone vai pedir acesso à **Câmara**, **Microfone** (opcional para áudio) e **Notificações** (se ativar o lembrete diário).
- **Acesso aos ficheiros:** Como `UIFileSharingEnabled` está ativo no `Info.plist`, pode aceder aos seus clipes originais, sidecars JSON e exportações diretamente na app **Ficheiros → No meu iPhone → 360/5s → 360_5S**.
- **Simulador vs. iPhone real:** O simulador do Xcode não tem câmara real; a app entra automaticamente em *fallback honesto* (Diário, Studio e Definições funcionam normalmente).
- **Testes unitários:** O workflow `.github/workflows/ios-build.yml` executa automaticamente os testes (`ThreeSixtyFiveSTests.swift`) no simulador antes de empacotar o `.ipa`.
