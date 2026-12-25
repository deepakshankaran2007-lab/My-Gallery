import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

const bg = Color(0xFF0D0D13);
const panel = Color(0xFF191923);
const accent = Color(0xFFB69CFF);

void main() => runApp(const MyGalleryApp());

class MyGalleryApp extends StatelessWidget {
  const MyGalleryApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'My Gallery',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: bg,
          colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark),
          useMaterial3: true,
          appBarTheme: const AppBarTheme(backgroundColor: bg, surfaceTintColor: Colors.transparent),
          cardTheme: CardThemeData(color: panel, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
        ),
        home: const GalleryHome(),
      );
}

class MediaItem {
  MediaItem({required this.id, required this.name, required this.data, required this.video, this.favorite = false, this.hidden = false, this.album = 'All items'});
  final String id, name;
  final Uint8List data;
  final bool video;
  bool favorite, hidden;
  String album;
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'data': base64Encode(data), 'video': video, 'favorite': favorite, 'hidden': hidden, 'album': album};
  factory MediaItem.fromJson(Map<String, dynamic> j) => MediaItem(id: j['id'], name: j['name'], data: base64Decode(j['data']), video: j['video'] == true, favorite: j['favorite'] == true, hidden: j['hidden'] == true, album: j['album'] ?? 'All items');
}

class GalleryHome extends StatefulWidget {
  const GalleryHome({super.key});
  @override
  State<GalleryHome> createState() => _GalleryHomeState();
}

class _GalleryHomeState extends State<GalleryHome> {
  final picker = ImagePicker();
  final items = <MediaItem>[];
  final albums = <String>['All items', 'Camera', 'Downloads', 'Screenshots'];
  int tab = 0;
  String query = '', selectedAlbum = 'All items';
  bool loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final saved = prefs.getString('gallery_items_v1');
      if (saved != null) items.addAll((jsonDecode(saved) as List).map((e) => MediaItem.fromJson(Map<String, dynamic>.from(e))));
      final savedAlbums = prefs.getStringList('gallery_albums_v1');
      if (savedAlbums != null) { albums..clear()..addAll(savedAlbums); if (!albums.contains('All items')) albums.insert(0, 'All items'); }
    } catch (_) { /* Ignore a damaged local cache and keep the app usable. */ }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      await prefs.setString('gallery_items_v1', jsonEncode(items.map((e) => e.toJson()).toList()));
      await prefs.setStringList('gallery_albums_v1', albums);
    } catch (_) { _message('Storage is full. Remove large videos or photos and try again.'); }
  }

  void _message(String value) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value))); }

  Future<void> _addPhotos() async {
    try {
      final files = await picker.pickMultiImage(imageQuality: 90, maxWidth: 2400);
      for (final file in files) {
        final bytes = await file.readAsBytes();
        if (!items.any((e) => e.name == file.name && !e.video)) items.add(MediaItem(id: '${DateTime.now().microsecondsSinceEpoch}_${items.length}', name: file.name, data: bytes, video: false));
      }
      if (mounted) setState(() {});
      await _save();
    } catch (e) { _message('Unable to add photos: $e'); }
  }

  Future<void> _addVideo() async {
    try {
      final file = await picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 10));
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!items.any((e) => e.name == file.name && e.video)) items.add(MediaItem(id: '${DateTime.now().microsecondsSinceEpoch}_${items.length}', name: file.name, data: bytes, video: true));
      if (mounted) setState(() {});
      await _save();
    } catch (e) { _message('Unable to add video: $e'); }
  }

  Future<void> _addMenu() async {
    showModalBottomSheet(context: context, backgroundColor: panel, builder: (ctx) => SafeArea(child: Wrap(children: [
      ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Import photos'), onTap: () { Navigator.pop(ctx); _addPhotos(); }),
      ListTile(leading: const Icon(Icons.video_library_outlined), title: const Text('Import video'), onTap: () { Navigator.pop(ctx); _addVideo(); }),
      ListTile(leading: const Icon(Icons.create_new_folder_outlined), title: const Text('Create album'), onTap: () { Navigator.pop(ctx); _createAlbum(); }),
    ])));
  }

  Future<void> _createAlbum() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: const Text('New album'), content: TextField(controller: controller, autofocus: true, decoration: const InputDecoration(hintText: 'Album name')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Create'))]));
    if (name == null || name.isEmpty) return;
    if (albums.any((a) => a.toLowerCase() == name.toLowerCase())) { _message('That album already exists.'); return; }
    setState(() { albums.add(name); selectedAlbum = name; tab = 1; }); await _save();
  }

  Future<bool> _unlockHidden() async {
    final c = TextEditingController();
    final value = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: const Text('Private folder'), content: TextField(controller: c, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Enter PIN (default 1234)')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Unlock'))]));
    if (value == '1234') { setState(() { tab = 4; }); return true; }
    if (value != null) _message('Incorrect PIN.');
    return false;
  }

  List<MediaItem> get visibleItems {
    Iterable<MediaItem> list = items;
    if (tab == 0) list = list.where((e) => !e.video && !e.hidden);
    if (tab == 1) list = list.where((e) => !e.video && !e.hidden && (selectedAlbum == 'All items' || e.album == selectedAlbum));
    if (tab == 2) list = list.where((e) => e.favorite && !e.hidden);
    if (tab == 3) list = list.where((e) => e.video && !e.hidden);
    if (tab == 4) list = list.where((e) => e.hidden);
    if (query.isNotEmpty) list = list.where((e) => e.name.toLowerCase().contains(query.toLowerCase()));
    return list.toList().reversed.toList();
  }

  Future<void> _toggleFavorite(MediaItem item) async { setState(() => item.favorite = !item.favorite); await _save(); }
  Future<void> _toggleHidden(MediaItem item) async { setState(() { item.hidden = !item.hidden; if (item.hidden) item.favorite = false; }); await _save(); _message(item.hidden ? 'Moved to private folder.' : 'Restored from private folder.'); }
  Future<void> _delete(MediaItem item) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Delete item?'), content: Text('Remove "${item.name}" from My Gallery?'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete'))]));
    if (yes == true) { setState(() => items.remove(item)); await _save(); }
  }

  Future<void> _assignAlbum(MediaItem item) async {
    final chosen = await showModalBottomSheet<String>(context: context, backgroundColor: panel, builder: (ctx) => SafeArea(child: ListView(shrinkWrap: true, children: [for (final a in albums.where((a) => a != 'All items')) ListTile(leading: const Icon(Icons.folder_outlined), title: Text(a), onTap: () => Navigator.pop(ctx, a))])));
    if (chosen != null) { setState(() => item.album = chosen); await _save(); }
  }

  void _openItem(MediaItem item) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => item.video ? VideoViewer(item: item) : PhotoViewer(item: item, onFavorite: () => _toggleFavorite(item))));
  }

  @override
  Widget build(BuildContext context) {
    final list = visibleItems;
    final titles = ['Photos', 'Albums', 'Favorites', 'Videos', 'Private folder'];
    return Scaffold(
      appBar: AppBar(title: Row(children: [Container(width: 36, height: 36, decoration: BoxDecoration(color: accent.withOpacity(.16), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.photo_library_rounded, color: accent)), const SizedBox(width: 10), const Text('My Gallery', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.4))]), actions: [IconButton(tooltip: 'Search', onPressed: _searchDialog, icon: const Icon(Icons.search)), PopupMenuButton<String>(onSelected: (v) { if (v == 'private') _unlockHidden(); if (v == 'import') _addMenu(); if (v == 'about') showAboutDialog(context: context, applicationName: 'My Gallery', applicationVersion: '1.1.0', children: const [Text('A private, local-first photo and video organizer.')]); }, itemBuilder: (_) => const [PopupMenuItem(value: 'private', child: Text('Private folder')), PopupMenuItem(value: 'import', child: Text('Import media')), PopupMenuItem(value: 'about', child: Text('About'))])]),
      body: loading ? const Center(child: CircularProgressIndicator()) : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 4), child: Text(titles[tab], style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -.7))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text('${list.length} ${tab == 3 ? 'videos' : 'photos'}', style: TextStyle(color: Colors.grey.shade500))),
        if (tab == 1) SizedBox(height: 58, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 10, 16, 4), children: [for (final a in albums) Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(a), selected: selectedAlbum == a, onSelected: (_) => setState(() => selectedAlbum = a))) ])),
        if (tab == 4) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: Text('Private on this device • PIN protected (default 1234)', style: TextStyle(color: Colors.orange.shade200, fontSize: 12))),
        const SizedBox(height: 10),
        Expanded(child: list.isEmpty ? _Empty(icon: tab == 3 ? Icons.movie_outlined : tab == 1 ? Icons.folder_open_outlined : Icons.photo_library_outlined, title: query.isNotEmpty ? 'No matches found' : 'Your gallery is empty', detail: query.isNotEmpty ? 'Try another search.' : 'Tap the + button to import photos and videos.') : GridView.builder(padding: const EdgeInsets.fromLTRB(14, 4, 14, 18), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 9, mainAxisSpacing: 9, childAspectRatio: .82), itemCount: list.length, itemBuilder: (ctx, i) => _MediaTile(item: list[i], onTap: () => _openItem(list[i]), onMore: () => _itemMenu(list[i])))),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: _addMenu, backgroundColor: accent, foregroundColor: const Color(0xFF21163B), icon: const Icon(Icons.add), label: const Text('Add media', style: TextStyle(fontWeight: FontWeight.bold))),
      bottomNavigationBar: NavigationBar(backgroundColor: const Color(0xFF15151E), selectedIndex: tab > 3 ? 2 : tab, onDestinationSelected: (i) { if (i == 2 && tab == 4) { setState(() { tab = 0; }); } else { setState(() { tab = i; query = ''; if (i == 1) selectedAlbum = 'All items'; }); } }, destinations: const [NavigationDestination(icon: Icon(Icons.photo_outlined), selectedIcon: Icon(Icons.photo), label: 'Photos'), NavigationDestination(icon: Icon(Icons.folder_outlined), selectedIcon: Icon(Icons.folder), label: 'Albums'), NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'Favorites'), NavigationDestination(icon: Icon(Icons.video_library_outlined), selectedIcon: Icon(Icons.video_library), label: 'Videos')]),
    );
  }

  Future<void> _searchDialog() async {
    final c = TextEditingController(text: query);
    final value = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: const Text('Search gallery'), content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'File name')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Search'))]));
    if (value != null) setState(() => query = value);
  }

  Future<void> _itemMenu(MediaItem item) async {
    showModalBottomSheet(context: context, backgroundColor: panel, builder: (ctx) => SafeArea(child: Wrap(children: [
      if (!item.video) ListTile(leading: const Icon(Icons.favorite_border), title: Text(item.favorite ? 'Remove from favorites' : 'Add to favorites'), onTap: () { Navigator.pop(ctx); _toggleFavorite(item); }),
      if (!item.video && !item.hidden) ListTile(leading: const Icon(Icons.folder_outlined), title: const Text('Move to album'), onTap: () { Navigator.pop(ctx); _assignAlbum(item); }),
      ListTile(leading: const Icon(Icons.lock_outline), title: Text(item.hidden ? 'Restore from private folder' : 'Move to private folder'), onTap: () { Navigator.pop(ctx); _toggleHidden(item); }),
      ListTile(leading: const Icon(Icons.delete_outline, color: Colors.redAccent), title: const Text('Delete', style: TextStyle(color: Colors.redAccent)), onTap: () { Navigator.pop(ctx); _delete(item); }),
    ])));
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile({required this.item, required this.onTap, required this.onMore});
  final MediaItem item; final VoidCallback onTap, onMore;
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: Stack(fit: StackFit.expand, children: [
    if (item.video) Container(color: const Color(0xFF292536), child: const Center(child: Icon(Icons.play_circle_fill_rounded, size: 44, color: accent))) else Image.memory(item.data, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: panel, child: Icon(Icons.broken_image_outlined))),
    if (item.video) const Positioned(bottom: 8, left: 8, child: Icon(Icons.videocam, size: 16)),
    if (item.favorite) const Positioned(top: 7, left: 7, child: Icon(Icons.favorite, color: Colors.pinkAccent, size: 17)),
    Positioned(top: 2, right: 2, child: IconButton(onPressed: onMore, icon: const Icon(Icons.more_vert), style: IconButton.styleFrom(backgroundColor: Colors.black45, foregroundColor: Colors.white, minimumSize: const Size(30, 30), padding: EdgeInsets.zero))),
    Positioned(bottom: 0, left: 0, right: 0, child: Container(padding: const EdgeInsets.fromLTRB(7, 18, 7, 7), decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87])), child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)))),
  ])));
}

class PhotoViewer extends StatelessWidget {
  const PhotoViewer({super.key, required this.item, required this.onFavorite});
  final MediaItem item; final VoidCallback onFavorite;
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: Colors.black, appBar: AppBar(backgroundColor: Colors.black, title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis), actions: [IconButton(onPressed: onFavorite, icon: Icon(item.favorite ? Icons.favorite : Icons.favorite_border, color: item.favorite ? Colors.pinkAccent : null))]), body: Center(child: InteractiveViewer(minScale: .5, maxScale: 6, child: Image.memory(item.data, fit: BoxFit.contain))));
}

class VideoViewer extends StatefulWidget { const VideoViewer({super.key, required this.item}); final MediaItem item; @override State<VideoViewer> createState() => _VideoViewerState(); }
class _VideoViewerState extends State<VideoViewer> {
  VideoPlayerController? controller; String? error;
  @override void initState() { super.initState(); _init(); }
  Future<void> _init() async {
    try {
      final ext = widget.item.name.toLowerCase();
      final mime = ext.endsWith('.webm') ? 'video/webm' : ext.endsWith('.mov') ? 'video/quicktime' : 'video/mp4';
      final c = VideoPlayerController.networkUrl(Uri.dataFromBytes(widget.item.data, mimeType: mime));
      controller = c; await c.initialize(); await c.setLooping(true); if (mounted) setState(() {});
    } catch (e) { if (mounted) setState(() => error = 'This video could not be played in this browser or device.'); }
  }
  @override void dispose() { controller?.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(widget.item.name)), body: Center(child: error != null ? Padding(padding: const EdgeInsets.all(24), child: Text(error!, textAlign: TextAlign.center)) : controller == null || !controller!.value.isInitialized ? const CircularProgressIndicator() : AspectRatio(aspectRatio: controller!.value.aspectRatio, child: Stack(alignment: Alignment.bottomCenter, children: [VideoPlayer(controller!), VideoProgressIndicator(controller!, allowScrubbing: true), Center(child: IconButton.filledTonal(onPressed: () => setState(() { controller!.value.isPlaying ? controller!.pause() : controller!.play(); }), iconSize: 40, icon: Icon(controller!.value.isPlaying ? Icons.pause : Icons.play_arrow)))]))));
}

class _Empty extends StatelessWidget { const _Empty({required this.icon, required this.title, required this.detail}); final IconData icon; final String title, detail; @override Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [Container(width: 86, height: 86, decoration: BoxDecoration(color: accent.withOpacity(.12), borderRadius: BorderRadius.circular(26)), child: Icon(icon, size: 42, color: accent)), const SizedBox(height: 18), Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)), const SizedBox(height: 7), Text(detail, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade500, height: 1.4))]))); }
