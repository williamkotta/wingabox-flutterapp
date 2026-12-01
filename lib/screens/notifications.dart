import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// In-app notifications (web notification bell): GET /notifications, POST /notifications/read.
Future<void> showNotifications(BuildContext context) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: Colors.white,
  builder: (_) => const FractionallySizedBox(heightFactor: .75, child: _NotificationsSheet()),
);

class _NotificationsSheet extends StatefulWidget {
  const _NotificationsSheet();

  @override
  State<_NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<_NotificationsSheet> {
  final s = Session.instance;
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await s.api.get('notifications');
      setState(() {
        _items = (r['notifications'] as List? ?? []).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
        s.unread = asInt(r['unread']);
      });
      s.refreshUnread();
    } catch (e) {
      setState(() => _error = errorText(e));
    }
  }

  Future<void> _read([int? id]) async {
    try {
      await s.api.post('notifications/read', {'id': ?id});
      final now = DateTime.now().toIso8601String();
      setState(() {
        for (final n in _items ?? <Map<String, dynamic>>[]) {
          if (id == null || n['id'] == id) n['read_at'] ??= now;
        }
      });
      s.refreshUnread();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final unread = items?.where((n) => n['read_at'] == null).length ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
          child: Row(
            children: [
              Expanded(child: Text(t('Notifications'), style: Theme.of(context).textTheme.titleLarge)),
              if (unread > 0) TextButton(onPressed: () => _read(), child: Text(t('Mark all read'))),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: items == null
              ? (_error != null
                    ? Padding(padding: const EdgeInsets.all(20), child: ErrorNote(_error))
                    : const Center(child: CircularProgressIndicator()))
              : items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.notifications_off_outlined, size: 44, color: Kz.brand300),
                      const SizedBox(height: 8),
                      Text(t('No notifications yet.'), style: const TextStyle(color: Kz.muted)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(indent: 20, endIndent: 20),
                    itemBuilder: (_, i) {
                      final n = items[i];
                      final isUnread = n['read_at'] == null;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        onTap: isUnread ? () => _read(asInt(n['id'])) : null,
                        leading: CircleAvatar(
                          backgroundColor: isUnread ? Kz.yellow : Kz.brand100,
                          child: Icon(Icons.notifications_rounded, color: isUnread ? Colors.white : Kz.brand400, size: 20),
                        ),
                        title: Text(
                          t('${n['title'] ?? ''}'),
                          style: TextStyle(fontWeight: isUnread ? FontWeight.w900 : FontWeight.w700, color: Kz.ink),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ('${n['body'] ?? ''}'.isNotEmpty) Text(t('${n['body']}')),
                            const SizedBox(height: 2),
                            Text(date(n['created_at'], 'd MMM y, HH:mm'), style: const TextStyle(fontSize: 11.5, color: Kz.muted)),
                          ],
                        ),
                        trailing: isUnread ? const CircleAvatar(radius: 4, backgroundColor: Kz.blue) : null,
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
