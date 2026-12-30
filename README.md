# Notas por Cadeira

**Apontamentos, fotografias e gravações organizados por unidade curricular.**

Cristiano Sandu · 22505051 · Universidade Lusófona  
Sistemas Móveis e Embarcados · Projeto 2

## 1. Visão geral

O Notas por Cadeira é uma aplicação Android desenvolvida em Flutter para organizar os apontamentos das aulas. A ideia surgiu de um problema frequente durante o semestre. O texto fica num documento, as fotografias do quadro ficam na galeria e as explicações gravadas acabam noutra aplicação. Para rever uma aula, o estudante precisa de procurar a informação em vários sítios.

Nesta aplicação, cada nota tem um título, uma cadeira e um conteúdo. Durante uma aula de Data Mining, por exemplo, posso escrever os passos de preparação dos dados, destacar conceitos a negrito e juntar uma fotografia de um exercício. Também posso associar uma gravação de voz e guardar a localização da aula para a consultar mais tarde no mapa.

Quando chega a altura de estudar, posso escolher a cadeira, pesquisar termos sem me preocupar com acentos e ordenar os resultados por título ou data. As etiquetas escritas no texto, como `#exame`, ajudam a encontrar apontamentos relacionados. Para começar uma reflexão, posso ainda escolher uma citação do ZenQuotes e criar uma nota com o texto e o autor.

O Firebase associa os apontamentos à conta de cada estudante. A lista acompanha as alterações guardadas no Firestore e os anexos ficam no Storage. No dispositivo Android, o estudante pode ocultar a pré-visualização das notas, proteger uma nota específica e escolher o tema e o idioma da interface.

### Capturas de ecrã

A interface está em inglês. Os títulos e as cadeiras mantêm o idioma em que foram escritos.

| Início de sessão | Notas por cadeira | Citações | Editor de notas |
|:---:|:---:|:---:|:---:|
| ![Entrada por e-mail ou Google](docs/screenshots/login.webp) | ![Pesquisa, filtros e citação do dia](docs/screenshots/notas.webp) | ![Pesquisa por texto ou autor e acesso aos favoritos](docs/screenshots/citacoes.webp) | ![Nota com o nome do autor a negrito](docs/screenshots/editor.webp) |

| Citação repetida | Fotografias | Localização da nota | Google Maps |
|:---:|:---:|:---:|:---:|
| ![Aviso ao tentar inserir a mesma citação duas vezes](docs/screenshots/duplicado.webp) | ![Seleção de uma fotografia na galeria do Android](docs/screenshots/galeria.webp) | ![Coordenadas associadas à nota e opções para as atualizar ou remover](docs/screenshots/localizacao.webp) | ![Localização da nota aberta no Google Maps](docs/screenshots/mapa.webp) |

#### Perfil e segurança

| Tema claro · Bloqueio biométrico ativo | Tema escuro · Pré-visualização ativa |
|:---:|:---:|
| <img src="docs/screenshots/biometria.png" width="300" alt="Perfil em modo claro com o bloqueio biométrico ativo"> | <img src="docs/screenshots/modo-escuro.png" width="300" alt="Perfil em modo escuro com a pré-visualização das notas e a biometria ativas"> |

<!-- Inserir aqui a ligação pública para o vídeo de demonstração. -->

## 2. Funcionalidades

- Registo, entrada por email ou Google, recuperação da palavra-passe, sessão persistente e perfil.
- Criação, consulta, edição e eliminação de notas com formatação, títulos e listas.
- Pesquisa por palavras e etiquetas, filtro por cadeira, ordenação, sugestões e histórico local.
- Câmara, galeria, ampliação de fotografias e indicação do progresso de envio.
- Gravação de voz até cinco minutos, pré-escuta e leitor no detalhe da nota.
- Localização GPS opcional, mapa integrado e abertura externa no Google Maps.
- Bloqueio da aplicação ou de notas individuais no Android. As notas protegidas ficam ocultas na pesquisa e nas sugestões.
- Citações diárias, aleatórias e favoritas, com pesquisa local por texto ou autor.
- Temas claro, escuro e automático. Interface em português de Portugal e inglês do Reino Unido.

## 3. Arquitetura

| Pasta | Responsabilidade |
|---|---|
| [lib/models](lib/models) | Representar notas e converter o documento do editor para armazenamento. |
| [lib/providers](lib/providers) | Gerir sessão, filtros, preferências e bloqueio. |
| [lib/services](lib/services) | Comunicar com Firebase, ZenQuotes e serviços de localização. |
| [lib/screens](lib/screens) | Apresentar os ecrãs de acesso, perfil, lista, detalhe e edição. |
| [lib/widgets](lib/widgets) | Reutilizar o editor, leitor de áudio, mapa, fotografias e controlos biométricos. |
| [test](test) | Verificar o comportamento dos componentes e serviços com testes automatizados. |

O `StreamBuilder` em [main.dart](lib/main.dart) acompanha a sessão. O `MultiProvider` usa o UID como chave para recriar o estado quando muda a conta. O `AuthProvider` coordena o acesso, o `DataProvider` aplica os filtros, o `SettingsProvider` guarda as preferências e o `AppLock` controla o bloqueio. O idioma é uma preferência do dispositivo, gerida pelo `AppLanguage`.

```mermaid
flowchart TD
    UI[Ecrãs e widgets] --> P[Providers]
    P --> A[AuthService]
    A --> F[Firebase Authentication]
    P --> N[NoteStore]
    N --> D[Cloud Firestore]
    N --> S[StorageService]
    S --> B[Firebase Storage]
    UI --> Q[QuoteService]
    Q --> Z[ZenQuotes]
    Q --> C[Cache local]
```

## 4. Instalação e execução

### Preparação no Windows

Usar Android Studio com Android SDK, Git, Flutter, Firebase CLI e um dispositivo Android ou emulador com Google Play. Consultar os requisitos de versão na secção 7.

```powershell
git clone https://github.com/Cristianosandu27/project2-notes-app-cristiano-sandu.git
cd project2-notes-app-cristiano-sandu
flutter doctor
flutter pub get
firebase login
dart pub global activate flutterfire_cli
```

### Configurar um ambiente Firebase próprio

1. Criar um projeto na [consola Firebase](https://console.firebase.google.com/) e registar a aplicação Android com o identificador `com.example.notas_por_cadeira`.
2. Criar uma base de dados Cloud Firestore e um bucket de Storage. Aplicar as regras indicadas na secção 5 no projeto de teste.
3. Ativar Email/Palavra-passe e Google em Authentication. Selecionar o email de suporte para o Google.
4. Executar `.\android\gradlew.bat -p android signingReport` e adicionar a impressão SHA-1 da variante debug à aplicação Android no Firebase.
5. Executar `flutterfire configure --platforms=android` e selecionar o projeto criado. Confirmar que foi gerado `lib/firebase_options.dart`.
6. Obter o `google-services.json` atualizado nas definições da aplicação Firebase e colocá-lo em `android/app/`. Estes dois ficheiros de configuração são locais.

### Testar e iniciar

```powershell
flutter analyze
flutter test
flutter devices
flutter run
```

Se aparecer uma lista de dispositivos, escolher o Android. Para testar o mapa integrado, ativar o Maps SDK for Android e configurar uma chave restrita ao pacote Android e à assinatura usada. Executar no PowerShell com a chave introduzida no pedido interativo.

```powershell
$mapsKey = Read-Host "Chave Google Maps" -AsSecureString
flutter run --dart-define="MAPS_API_KEY=$([System.Net.NetworkCredential]::new('', $mapsKey).Password)"
```

Com o arranque simples, o botão da localização abre o Google Maps externamente.

## 5. Configuração do Firebase

| Caminho | Dados |
|---|---|
| `users/{uid}/notes/{noteId}` | Título, cadeira, conteúdo, datas de criação e alteração, formatação e referências opcionais aos anexos e localização. |
| `users/{uid}/imageCleanup/{fileName}` | Identificador da nota e data de registo de um anexo pendente de limpeza. |
| `users/{uid}/items/{noteId}/{fileName}.jpg` | Imagem comprimida em JPEG. |
| `users/{uid}/items/{noteId}/audio/{fileName}.m4a` | Gravação de voz em AAC. |

As [regras do Firestore](firestore.rules) verificam o UID, os campos permitidos, as datas e os nomes dos ficheiros. As [regras do Storage](storage.rules) verificam o proprietário, o tipo e o tamanho dos anexos. Cada nota aceita até seis imagens, com limite de 5 MiB por imagem, e uma gravação até 10 MiB.

A lista recebe alterações em tempo real por ordem decrescente de `updatedAt`. O serviço regista os novos anexos em lote antes de os enviar. Uma transação confirma as alterações da nota e atualiza os registos de limpeza. Antes de apagar um ficheiro, o serviço consulta o servidor para verificar se a nota ainda o utiliza.

## 6. API REST

O [QuoteService](lib/services/quote_service.dart) faz pedidos HTTP GET ao [ZenQuotes](https://zenquotes.io/).

| Endpoint | Utilização | Reutilização local |
|---|---|---|
| `/api/today` | Citação do dia na lista e no editor | Até mudar o dia local |
| `/api/quotes` | Explorar e pesquisar citações | Uma hora |
| `/api/random` | Pedir uma citação aleatória | Novo pedido, sujeito ao limite do serviço |

Exemplo ilustrativo dos campos usados pela aplicação, com texto fictício.

```json
[
  {
    "q": "Rever uma aula começa por fazer uma boa pergunta.",
    "a": "Autor de exemplo"
  }
]
```

A aplicação valida o texto e o autor, elimina duplicados e combina pedidos simultâneos para a mesma seleção. Se o serviço limitar os pedidos, aguarda 30 segundos antes de tentar novamente. Quando existe uma seleção guardada, apresenta-a com um aviso.

## 7. Tecnologias

O [pubspec.lock](pubspec.lock) indica Flutter ≥ 3.47.0 e Dart ≥ 3.13.2 e < 4.0.0. Para consultar a versão instalada, executar `flutter --version`.

| Área | Pacotes e versões resolvidas |
|---|---|
| Estado e preferências | provider 6.1.6, shared_preferences 2.5.6 |
| Firebase | firebase_core 4.2.0, firebase_auth 6.1.1, cloud_firestore 6.0.3, firebase_storage 13.0.3 |
| Identidade | google_sign_in 7.2.0, local_auth 3.0.4 |
| Editor e imagens | flutter_quill 11.6.0, image_picker 1.2.4, flutter_image_compress 2.5.1 |
| Localização | geolocator 14.0.2, google_maps_flutter 2.20.1, url_launcher 6.3.3 |
| Áudio | record 6.2.1, audioplayers 6.8.1, path_provider 2.1.7 |
| Rede | http 1.1.0 |

## 8. Desafios e soluções

**Eliminar fotografias sem perder anexos.** Ao editar uma nota, retirar uma fotografia da pré-visualização e cancelar a edição deve preservar o ficheiro. Passei a confirmar a alteração no Firestore antes de eliminar os anexos removidos. Aprendi a tratar a gravação da nota e a limpeza do Storage como operações que podem falhar separadamente.

**Preservar apontamentos antigos.** O editor formata o conteúdo com Quill e mantém uma representação em texto simples. Assim, consigo abrir notas anteriores e pesquisar palavras sem interpretar a formatação.

**Proteger a privacidade na lista.** Ocultar o conteúdo no detalhe deixava outros pontos de acesso à informação. A aplicação substitui o cartão por um identificador numérico e exclui as notas bloqueadas das sugestões e dos resultados.

### Verificação manual

- Criar uma nota com duas imagens, retirar uma e cancelar. Repetir e guardar. Confirmar o resultado no Storage.
- Trocar de conta e verificar o isolamento das notas. Testar no simulador de regras o acesso do proprietário, de outro utilizador e de um visitante sem sessão.
- Gravar voz, observar o nível do microfone e comparar a pré-escuta com a reprodução após guardar.
- Bloquear uma nota, cancelar o pedido de autenticação e repetir com a impressão digital registada.
- Trocar o idioma e o tema, reiniciar a aplicação e verificar as preferências.

## 9. Limitações e melhorias futuras

A confirmação das transações requer ligação à Internet. A recuperação de anexos pendentes depende de uma nova sessão da mesma conta e processa até 50 registos com mais de 24 horas por tentativa. O bloqueio individual aplica-se à conta no dispositivo Android onde foi configurado.

A reprodução de voz no emulador continua em validação. Uma próxima versão poderá incluir uma fila de alterações offline, paginação para coleções extensas e testes de integração num dispositivo físico.

## 10. Créditos

- **Desenvolvimento** — Cristiano Sandu, Universidade Lusófona.
- **Citações** — [ZenQuotes](https://zenquotes.io/).
- **Mapas** — [Google Maps Platform](https://developers.google.com/maps/documentation/android-sdk).
- **Interface** — [Flutter Material](https://api.flutter.dev/flutter/material/material-library.html) e [Flutter Quill](https://pub.dev/packages/flutter_quill).
- **Referências técnicas** — [Configuração do Firebase para Flutter](https://firebase.google.com/docs/flutter/setup) e [autenticação federada](https://firebase.google.com/docs/auth/flutter/federated-auth).
