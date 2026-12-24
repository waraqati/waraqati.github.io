import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../state/home_controller.dart';
import '../../state/papers_store.dart';
import '../../widgets/centered_body.dart';
import 'paper_card.dart';

/// كل الأوراق مع بحث بالعنوان أو المادة أو الصف أو المدرسة.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.focusField = true});

  final bool focusField;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final papers = context.watch<PapersStore>().list(
      sort: context.watch<HomeController>().sort,
      query: _query,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('أوراقي')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: CenteredBody(
              child: TextField(
                autofocus: widget.focusField,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'العنوان أو المادة أو الصف',
                  prefixIcon: Icon(Icons.search, color: AppColors.muted),
                ),
              ),
            ),
          ),
          Expanded(
            child: papers.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      _query.trim().isEmpty
                          ? 'لا توجد أوراق بعد.'
                          : 'لا توجد ورقة تطابق «${_query.trim()}».',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      16 + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: papers.length,
                    itemBuilder: (_, i) => CenteredBody(
                      child: PaperCard(
                        key: ValueKey(papers[i].id),
                        paper: papers[i],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
