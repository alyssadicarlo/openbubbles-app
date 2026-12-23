import 'dart:async';
import 'dart:io';

import 'package:bluebubbles/app/components/avatars/contact_avatar_group_widget.dart';
import 'package:bluebubbles/app/layouts/settings/widgets/content/next_button.dart';
import 'package:bluebubbles/app/wrappers/theme_switcher.dart';
import 'package:bluebubbles/database/io/handle.dart';
import 'package:bluebubbles/database/io/chat.dart';
import 'package:bluebubbles/helpers/helpers.dart';
import 'package:bluebubbles/app/layouts/settings/widgets/settings_widgets.dart';
import 'package:bluebubbles/app/wrappers/stateful_boilerplate.dart';
import 'package:bluebubbles/services/rustpush/rustpush_service.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:bluebubbles/utils/logger/logger.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:get/get.dart';
import 'package:bluebubbles/src/rust/api/api.dart' as api;
import 'package:external_path/external_path.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:bluebubbles/app/layouts/facetime/facetime_creator.dart';

class FaceTimePanel extends StatefulWidget {
  @override
  State<StatefulWidget> createState() => _FaceTimePanelState();
}

class _FaceTimePanelState extends OptimizedState<FaceTimePanel> {

  @override
  void initState() {
    super.initState();
    pushService.updateState();
  }

  @override
  void dispose() {
    // refreshTimer?.cancel();
    super.dispose();
  }

  Widget buildSession(api.FTSession session, bool active) {
    var participants = session.members.where((a) => !session.myHandles.contains(a.handle)).map((a) {
      if (a.nickname != null) {
        return Handle(address: "Maybe: ${a.nickname}");
      } else {
        return RustPushBBUtils.rustHandleToBB(a.handle);
      }
    }).toList();
    return SettingsTile(
      key: ValueKey(session.groupId),
      title: participants.isEmpty ? "Empty" : participants.map((a) => a.displayName).join(", "),
      subtitle: active ? "Tap to Join" : "FaceTime",
      leading: ContactAvatarGroupWidget(
              chat: Chat(guid: "", participants: participants),
              size: 40,
              editable: false,
            ),
      trailing: active ? Container(
        child: Icon(CupertinoIcons.videocam_fill, size: 20, color: context.theme.colorScheme.onBubble(context, false),),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.theme.colorScheme.bubble(context, false),
        ),
      ) : Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (session.mode == api.FTMode.outgoing)
          Icon(Icons.call_made, color: context.theme.colorScheme.bubble(context, false), size: 17,),
          if (session.mode == api.FTMode.incoming)
          Icon(Icons.call_received, color: context.theme.colorScheme.bubble(context, false), size: 17,),
          if (session.mode == api.FTMode.missed)
          const Icon(Icons.call_missed, color: Colors.redAccent, size: 17),
          if (session.mode == api.FTMode.missedOutgoing)
          const Icon(Icons.call_missed_outgoing, color: Colors.redAccent, size: 17),
          if (session.mode != null)
          const SizedBox(width: 5),
          if (session.startTime != null)
          Text(
            buildDate(DateTime.fromMillisecondsSinceEpoch(session.startTime!)),
            style: context.theme.textTheme.bodyMedium!.apply(color: context.theme.colorScheme.outline.withOpacity(0.85)),
          ),
        ]
      ),
      onTap: () async {
        if (session.members.length == 2 && !active) {
          // 1-1 facetime, call again
          await pushService.placeOutgoingCall(session.myHandles.first, [session.members.firstWhere((a) => !session.myHandles.contains(a.handle)).handle]);
          return;
        }
        pushService.chosenFTRoomGuid = session.groupId;
        // should be cached
        var link = await api.getFtLink(facetime: pushService.state!.ftClient, usage: "next");
        var desc = participants.map((p) => p.displayName).join(" & ");
        // rotate link
        pushService.rotateLink().catchError((e, s) {
          Logger.error("Failed to rotate link", error: e, trace: s);
        });

        if (Platform.isAndroid) {
          await mcs.invokeMethod("launch-facetime", {'link': link, 'desc': desc, 'callUuid': session.groupId});
        } else {
          await launchUrl(
              Uri.parse(link),
              mode: LaunchMode.externalApplication
          );
        }
      },
    );
  }

  void _newCall(BuildContext context) {
    Navigator.of(context).push(
      ThemeSwitcher.buildPageRoute(builder: (context) => const FaceTimeCreator()),
    );
  }

  Widget _materialCalls(BuildContext context) {
    final scheme = context.theme.colorScheme;
    final active = pushService.activeSessions.toList();
    final recent = pushService.sessions.toList();
    return Scaffold(
      backgroundColor: scheme.background,
      appBar: AppBar(
        backgroundColor: scheme.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Calls', style: context.theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                child: Material(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(24),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => _newCall(context),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(children: [
                        CircleAvatar(
                          radius: 25,
                          backgroundColor: scheme.primary,
                          foregroundColor: scheme.onPrimary,
                          child: const Icon(Icons.video_call_rounded, size: 30),
                        ),
                        const SizedBox(width: 16),
                        Expanded(child: Text('New FaceTime call', style: context.theme.textTheme.titleLarge?.copyWith(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700))),
                        Icon(Icons.arrow_forward_rounded, color: scheme.onPrimaryContainer),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            if (active.isNotEmpty) ...[
              SliverToBoxAdapter(child: _callSectionTitle(context, 'Active calls')),
              SliverList(delegate: SliverChildBuilderDelegate(
                (context, index) => _callCard(context, buildSession(active[index], true)),
                childCount: active.length,
              )),
            ],
            if (recent.isNotEmpty) ...[
              SliverToBoxAdapter(child: _callSectionTitle(context, 'Recent calls')),
              SliverList(delegate: SliverChildBuilderDelegate(
                (context, index) => _callCard(context, buildSession(recent[index], false)),
                childCount: recent.length,
              )),
            ],
            if (active.isEmpty && recent.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.video_camera_front_outlined, size: 56, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 16),
                    Text('No recent calls', style: context.theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text('Incoming and outgoing FaceTime calls will appear here.', textAlign: TextAlign.center, style: context.theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  ]),
                )),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _callSectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
    child: Text(title, style: context.theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
  );

  Widget _callCard(BuildContext context, Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
    child: Material(
      color: context.theme.colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Obx(() => material ? _materialCalls(context) : SettingsScaffold(
        title: "Video Calls",
        initialHeader: pushService.activeSessions.isEmpty ? "Calls" : "Active",
        iosSubtitle: iosSubtitle,
        materialSubtitle: materialSubtitle,
        tileColor: tileColor,
        headerColor: headerColor,
        actions: [
          IconButton(
            icon: Icon(iOS ? CupertinoIcons.add : Icons.add, color: context.theme.colorScheme.primary),
            onPressed: () {
              Navigator.of(context).push(
                ThemeSwitcher.buildPageRoute(
                  builder: (context) => const FaceTimeCreator(),
                ),
              );
            },
          ),
        ],
        bodySlivers: [
          SliverList(
            delegate: SliverChildListDelegate(
              <Widget>[
                if (pushService.activeSessions.isNotEmpty)
                SettingsSection(
                  backgroundColor: tileColor,
                  children: pushService.activeSessions.map((s) => buildSession(s, true)).toList(),
                ),
                if (pushService.activeSessions.isNotEmpty && pushService.sessions.isNotEmpty)
                SettingsHeader(
                    iosSubtitle: iosSubtitle,
                    materialSubtitle: materialSubtitle,
                    text: "Calls"),
                if (pushService.sessions.isNotEmpty)
                SettingsSection(
                  backgroundColor: tileColor,
                  children: [
                    ListView.builder(itemBuilder: (context, idx) => buildSession(pushService.sessions[idx], false), itemCount: pushService.sessions.length,
                      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), findChildIndexCallback: (key) => findChildIndexByKey(pushService.sessions, key, (item) => item.groupId),)
                  ]
                ),
                if (pushService.sessions.isEmpty && pushService.activeSessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 30),
                  child: Text("No Calls! Users can add you to FaceTime calls. They'll show up here, where you can join them.", style: context.textTheme.bodyMedium!,),
                ),
              ]),
          )
        ])
      );
  }

  void saveSettings() {
    ss.saveSettings();
  }
}
