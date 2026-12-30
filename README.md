# Notas por Cadeira · Projeto 2 de SME

Cristiano Sandu · 22505051 · Universidade Lusófona

## Fase 2 — Fotografias nas notas

Abre a pasta do projeto no Android Studio. Antes de guardar notas, publica o conteúdo de firestore.rules no separador Regras do Firestore. Esta versão aceita os campos antigos, a lista opcional images e a fila de limpeza. Confirma que as regras do Storage correspondem a storage.rules. Se tiveres acrescentado outras coleções ao projeto, preserva as respetivas regras ao integrar as novas.

Cada nota aceita até seis fotografias. A app comprime cada imagem para JPEG antes do envio e rejeita ficheiros acima de 5 MiB. O Storage guarda os ficheiros em users/{uid}/items/{noteId}/{nome}. A nota guarda os nomes em images e a aplicação obtém os endereços de descarga ao abrir o detalhe. O envio só começa ao guardar. É necessária ligação à Internet para confirmar a transação no Firestore.

A coleção users/{uid}/imageCleanup regista os ficheiros pendentes. Se a eliminação imediata falhar, a aplicação tenta novamente ao iniciar uma sessão de notas após 24 horas. A recuperação depende de voltar a abrir a app com a mesma conta.

### Teste no Android

1. Abre uma nota antiga e verifica o conteúdo.
2. Cria uma nota de teste com título, cadeira e conteúdo. Tira uma fotografia e escolhe outra na galeria. Guarda e acompanha a percentagem.
3. Reabre a nota, amplia uma imagem e confirma os dois ficheiros no Storage.
4. Remove uma imagem e cancela a edição. Confirma que ambas continuam presentes. Repete e guarda. Verifica que resta uma.
5. Apaga a nota de teste e verifica a remoção da última imagem no Storage.
6. No simulador de regras, testa o acesso ao mesmo caminho com o UID do proprietário, com outro UID e sem autenticação. Só o primeiro deve ter acesso.

## Contas e preferências

Versão de desenvolvimento para Android. Usa o mesmo projeto Firebase do Projeto 1 e mantém as notas em `users/{uid}/notes`. Entra com a mesma conta para consultar os apontamentos anteriores.

## Arranque no Windows

Extrai o ZIP numa pasta própria e abre a pasta que contém este README e o pubspec.yaml no Android Studio. Usa o Flutter com Dart 3.13.2 ou superior da série 3, o Android SDK e um emulador Android com Google Play. Inicia o emulador. No PowerShell da raiz do projeto executa cada comando por ordem.

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

O primeiro comando atualiza o pubspec.lock com as novas dependências. Os testes de interface usam um serviço simulado. Valida a ligação real separadamente.

## Google num computador com outra chave de assinatura

1. Depois de obter as dependências, executa `flutter build apk --debug` para gerar a configuração local do Android. Na raiz executa `.\android\gradlew.bat -p android signingReport`. Se o terminal pedir Java, usa o JDK configurado no Android Studio.
2. Em Firebase Console → Definições do projeto → As tuas apps, seleciona com.example.notas_por_cadeira. Adiciona a impressão SHA-1 da variante debug do teu computador.
3. Em Authentication → Método de início de sessão, ativa Google e seleciona o email de suporte. Mantém Email/Palavra-passe ativo.
4. Volta às definições da aplicação Android, descarrega o google-services.json atualizado com o cliente OAuth Web e substitui android/app/google-services.json nesta cópia. A cópia incluída já contém os clientes OAuth Android e Web para o ambiente original.
5. Para a execução anterior e volta a executar `flutter run`. Testa com uma conta Google de teste.

Referência — https://firebase.google.com/docs/auth/flutter/federated-auth

## Validação manual

- Regista uma conta de teste com email e palavra-passe. Cria uma nota, fecha a aplicação e volta a abrir. Confirma que a sessão e a nota reaparecem.
- Abre o perfil pelo ícone no topo. Confirma o email e o método de acesso. Desativa a pré-visualização, volta à lista e verifica que o conteúdo fica oculto. Reinicia e confirma a preferência.
- Termina a sessão no perfil. Confirma que voltar atrás não revela as notas. Entra com outra conta e verifica a separação dos dados.
- No login, preenche apenas o email e toca em Esqueci-me da palavra-passe. Confirma a receção do email, define uma nova palavra-passe e entra com ela.
- Experimenta cancelar a escolha da conta Google e depois concluir o acesso. Verifica o método no perfil.

## Organização

- lib/providers — AuthProvider gere as operações de acesso e expõe o fluxo de sessão. DataProvider gere a pesquisa e os filtros sobre as notas. SettingsProvider guarda a preferência de pré-visualização por utilizador no dispositivo.
- lib/services — autenticação, acesso ao Firestore e citações ZenQuotes.
- lib/screens — acesso, perfil, lista de notas, detalhe e edição.
- lib/models — modelo Note e conversão de dados.
- test — testes do formulário de acesso.
