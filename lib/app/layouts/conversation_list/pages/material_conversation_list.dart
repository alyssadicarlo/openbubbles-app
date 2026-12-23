import 'package:bluebubbles/helpers/helpers.dart';
import 'package:bluebubbles/app/layouts/conversation_list/pages/conversation_list.dart';
import 'package:bluebubbles/app/layouts/conversation_list/widgets/conversation_list_fab.dart';
import 'package:bluebubbles/app/layouts/conversation_list/widgets/header/material_header.dart';
import 'package:bluebubbles/app/layouts/conversation_list/widgets/header/header_widgets.dart';
import 'package:bluebubbles/app/layouts/conversation_list/widgets/tile/list_item.dart';
import 'package:bluebubbles/app/wrappers/stateful_boilerplate.dart';
import 'package:bluebubbles/app/wrappers/scrollbar_wrapper.dart';
import 'package:bluebubbles/app/wrappers/theme_switcher.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart';
import 'package:get/get.dart';
import 'package:bluebubbles/database/models.dart';

class MaterialConversationList extends StatefulWidget {
  const MaterialConversationList({Key? key, required this.parentController});

  final ConversationListController parentController;

  @override
  State<MaterialConversationList> createState() => _MaterialConversationListState();
}

class _MaterialConversationListState extends OptimizedState<MaterialConversationList> {
  // Personal UI fork: presentation-only filters; never mutate the chat store.
  int _filter = 0;
  bool get isInbox => !showArchived && !showUnknown && !showDeleted;

  bool get showArchived => widget.parentController.showArchivedChats;
  bool get showUnknown => widget.parentController.showUnknownSenders;

  bool get showDeleted => widget.parentController.showDeletedMessages;

  RxList<Chat> get deletedChats => widget.parentController.deletedChats;

  Color get backgroundColor => ss.settings.windowEffect.value == WindowEffect.disabled
      ? context.theme.colorScheme.background
      : Colors.transparent;
  ConversationListController get controller => widget.parentController;

  @override
  void initState() {
    super.initState();
    // update widget when background color changes
    if (kIsDesktop) {
      ss.settings.windowEffect.listen((WindowEffect effect) {
        setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: <T>(bool didPop, T? other) {
        if (didPop) return;
        if (controller.selectedChats.isNotEmpty) {
          controller.clearSelectedChats();
          return;
        } else if (controller.showArchivedChats || controller.showUnknownSenders || controller.showDeletedMessages) {
          // Pop the current page
          Navigator.of(context).pop();
        } else {
          // Pop the app to exit the app
          SystemNavigator.pop();
        }
      },
      child: Container(
        color: backgroundColor,
        padding: EdgeInsets.only(top: kIsDesktop ? 30 : 0),
        child: Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(60),
            child: MaterialHeader(parentController: controller),
          ),
          backgroundColor: backgroundColor,
          extendBodyBehindAppBar: false,
          floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
          floatingActionButton: !showArchived && !showUnknown && !showDeleted
              ? ConversationListFAB(parentController: controller)
              : const SizedBox.shrink(),
          bottomNavigationBar: isInbox && !kIsDesktop ? SafeArea(
            top: false,
            child: LayoutBuilder(builder: (context, constraints) {
              if (constraints.maxWidth < 260) return const SizedBox.shrink();
              final scheme = context.theme.colorScheme;
              return Material(
                color: scheme.surface,
                child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(color: scheme.surface, border: Border(top: BorderSide(color: scheme.outline.withOpacity(0.14)))),
                child: Row(children: [
                  Expanded(child: _InboxAction(icon: Icons.forum_rounded, label: 'Messages', selected: true, onTap: () {
                    if (controller.materialScrollController.hasClients) controller.materialScrollController.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
                  })),
                  Expanded(child: _InboxAction(icon: Icons.video_call_outlined, label: 'Calls', onTap: () => goToFaceTime(context))),
                  Expanded(child: _InboxAction(icon: Icons.settings_outlined, label: 'Settings', onTap: () => goToSettings(context))),
                ]),
              ));
            }),
          ) : null,
          body: Obx(() {
            final source = showDeleted ? deletedChats : chats.chats.archivedHelper(showArchived).unknownSendersHelper(showUnknown);
            final _chats = isInbox && _filter != 0
                ? source.where((chat) => _filter == 1 ? GlobalChatService.unreadState(chat.guid).value : chat.isPinned == true).toList()
                : source.toList();

            Widget list;
            if (!chats.loadedChatBatch.value || _chats.isEmpty) {
              list = Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.forum_outlined, size: 46, color: context.theme.colorScheme.outline),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          !chats.loadedChatBatch.value
                              ? "Loading chats..."
                              : showArchived
                                  ? "You have no archived chats"
                                  : showUnknown
                                      ? "You have no messages from unknown senders :)"
                                      : showDeleted 
                                                  ? "You have no deleted chats" 
                                                  : _filter == 1 ? "You’re all caught up" : _filter == 2 ? "No pinned conversations" : "Your conversations will appear here",
                          style: context.theme.textTheme.labelLarge,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      if (!chats.loadedChatBatch.value) buildProgressIndicator(context, size: 15),
                    ],
                  ),
                ),
              );
            } else {
            list = NotificationListener(
              onNotification: (notif) {
                if (notif is ScrollStartNotification) {
                  controller.materialScrollStartPosition = controller.materialScrollController.offset;
                }
                return true;
              },
              child: ScrollbarWrapper(
                showScrollbar: true,
                controller: controller.materialScrollController,
                child: ListView.builder(
                      controller: controller.materialScrollController,
                      physics: ThemeSwitcher.getScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 100),
                      findChildIndexCallback: (key) => findChildIndexByKey(_chats, key, (item) => item.guid),
                      itemBuilder: (context, index) {
                        final chat = _chats[index];
                        return Container(
                          key: ValueKey(chat.guid),
                          child: ListItem(
                            chat: chat,
                            controller: controller,
                            showDeleted: showDeleted,
                            autofocus: index == 0,
                            update: () {
                              setState(() {});
                            }
                          )
                        );
                      },
                      itemCount: _chats.length,
                    ),
              ),
            );
            }
            return Column(children: [
              if (isInbox) LayoutBuilder(builder: (context, constraints) {
                if (constraints.maxWidth < 260) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Material(
                      color: context.theme.colorScheme.surfaceContainerHighest.withOpacity(0.65),
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => goToSearch(context),
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), child: Row(children: [
                          Icon(Icons.search_rounded, size: 22, color: context.theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 12),
                          Expanded(child: Text('Search messages', style: context.theme.textTheme.bodyLarge?.copyWith(color: context.theme.colorScheme.onSurfaceVariant))),
                        ])),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 4, children: List.generate(3, (i) => ChoiceChip(
                      label: Text(const ['All', 'Unread', 'Pinned'][i]), selected: _filter == i,
                      showCheckmark: false,
                      onSelected: (_) {
                        if (controller.selectedChats.isNotEmpty) controller.clearSelectedChats();
                        setState(() => _filter = i);
                      },
                    ))),
                  ]),
                );
              }),
              Expanded(child: list),
            ]);
          }),
        ),
      ),
    );
  }
}

class _InboxAction extends StatelessWidget {
  const _InboxAction({required this.icon, required this.label, required this.onTap, this.selected = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            decoration: BoxDecoration(color: selected ? scheme.primaryContainer : Colors.transparent, borderRadius: BorderRadius.circular(20)),
            child: Icon(icon, color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 3),
          Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? scheme.primary : scheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
