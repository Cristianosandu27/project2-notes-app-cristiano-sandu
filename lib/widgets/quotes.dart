import '../language.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/quote_service.dart';

class QuoteSource extends StatelessWidget {
  const QuoteSource({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () async {
      try {
        if (await launchUrl(Uri.https('zenquotes.io', '/'),
            mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {
        // The device may have no browser available.
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('Não foi possível abrir zenquotes.io.'))),
        );
      }
    },
    child: Text(context.tr('Fonte: ZenQuotes')),
  );
}

class DailyQuote extends StatefulWidget {
  const DailyQuote({super.key, required this.onCreate});
  final ValueChanged<String> onCreate;

  @override
  State<DailyQuote> createState() => _DailyQuoteState();
}

class _DailyQuoteState extends State<DailyQuote> with WidgetsBindingObserver {
  late Future<QuoteResult> result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    result = QuoteService.shared.load(QuoteFeed.today);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) reload();
  }

  void reload() {
    setState(() {
      result = QuoteService.shared.load(QuoteFeed.today);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(16),
    ),
    child: FutureBuilder<QuoteResult>(
      future: result,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final quote = data?.items.firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('Citação do dia'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            if (data == null) const LinearProgressIndicator(),
            if (quote != null)
              Text(quote, style: const TextStyle(
                fontFamily: 'serif', fontSize: 17, height: 1.3,
              )),
            if (data?.notice case final String message) Text(context.tr(message)),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (quote != null)
                  TextButton.icon(
                    onPressed: () => widget.onCreate(quote),
                    icon: const Icon(Icons.note_add_outlined),
                    label: Text(context.tr('Nota rápida')),
                  ),
                if (data?.notice != null)
                  IconButton(onPressed: reload, tooltip: context.tr('Tentar novamente'),
                      icon: const Icon(Icons.refresh)),
                const QuoteSource(),
              ],
            ),
          ],
        );
      },
    ),
  );
}

Future<String?> chooseQuote(BuildContext context, {required bool inserting}) {
  final uid = context.read<User>().uid;
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      builder: (_) => _QuotesPage(uid: uid, inserting: inserting),
    ),
  );
}

class _QuotesPage extends StatefulWidget {
  const _QuotesPage({required this.uid, required this.inserting});
  final String uid;
  final bool inserting;

  @override
  State<_QuotesPage> createState() => _QuotesPageState();
}

class _QuotesPageState extends State<_QuotesPage> {
  final service = QuoteService.shared;
  final search = TextEditingController();
  List<String>? favorites;
  bool saving = false;
  bool favoritesFailed = false;
  QuoteFeed? feed = QuoteFeed.quotes;
  QuoteResult? result;

  @override
  void initState() {
    super.initState();
    readFavorites();
    load(QuoteFeed.quotes);
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> readFavorites() async {
    try {
      final stored = await service.favorites(widget.uid);
      if (mounted) setState(() => favorites = stored);
    } catch (_) {
      if (mounted) setState(() => favoritesFailed = true);
    }
  }

  Future<void> toggle(String quote) async {
    if (saving || favorites == null) return;
    final next = [...favorites!];
    if (!next.remove(quote)) next.insert(0, quote);
    setState(() => saving = true);
    try {
      await service.saveFavorites(widget.uid, next);
      if (mounted) setState(() => favorites = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('Não foi possível alterar as favoritas.'))),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> load(QuoteFeed? next) async {
    search.clear();
    setState(() {
      feed = next;
      result = null;
    });
    if (next == null) return;
    final response = await service.load(next);
    if (mounted && feed == next) setState(() => result = response);
  }

  @override
  Widget build(BuildContext context) {
    final items = feed == null ? favorites : result?.items;
    final visible = QuoteService.search(items ?? const [], search.text);
    Widget filter(String label, QuoteFeed? value) => ChoiceChip(
      label: Text(label),
      showCheckmark: false,
      selected: feed == value,
      onSelected: (_) => load(value),
    );

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Citações'))),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: context.tr('Pesquisar por texto ou autor'),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                spacing: 6,
                children: [
                  filter(context.tr('Explorar'), QuoteFeed.quotes),
                  filter(context.tr('Hoje'), QuoteFeed.today),
                  filter(context.tr('Aleatória'), QuoteFeed.random),
                  filter(context.tr('Favoritas'), null),
                ],
              ),
            ),
            if (favoritesFailed)
              TextButton(
                onPressed: () {
                  setState(() => favoritesFailed = false);
                  readFavorites();
                },
                child: Text(context.tr('Erro nas favoritas. Tentar novamente')),
              ),
            if (result?.notice case final String message)
              TextButton(onPressed: () => load(feed), child: Text('${context.tr(message)} ${context.tr('Repetir')}')),
            Expanded(
              child: items == null
                  ? Center(child: feed == null && favoritesFailed
                      ? const SizedBox.shrink()
                      : const CircularProgressIndicator())
                  : visible.isEmpty
                      ? Center(child: Text(feed == null && items.isEmpty
                          ? context.tr('Usa a estrela para guardar uma citação.')
                          : context.tr('Sem resultados nesta seleção.')))
                      : ListView.separated(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: visible.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (context, index) {
                            final quote = visible[index];
                            final favorite = favorites?.contains(quote) ?? false;
                            return ListTile(
                              title: Text(quote),
                              subtitle: Text(widget.inserting
                                  ? context.tr('Inserir na nota')
                                  : context.tr('Criar nota rápida')),
                              onTap: () => Navigator.pop(context, quote),
                              trailing: IconButton(
                                tooltip: favorite ? context.tr('Retirar das favoritas') : context.tr('Adicionar às favoritas'),
                                icon: Icon(favorite ? Icons.star : Icons.star_border),
                                onPressed: saving || favorites == null
                                    ? null
                                    : () => toggle(quote),
                              ),
                            );
                          },
                        ),
            ),
            const QuoteSource(),
          ],
        ),
      ),
    );
  }
}
