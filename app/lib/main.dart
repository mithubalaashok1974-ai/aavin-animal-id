import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as im;
import 'package:image_picker/image_picker.dart';

import 'domain.dart';

const ink = Color(0xff17313d);
const blue = Color(0xff12647e);
const teal = Color(0xff087f70);
const muted = Color(0xff607580);
const surface = Color(0xfff4f7f8);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AnimalIdApp());
}

class AnimalIdApp extends StatelessWidget {
  const AnimalIdApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Aavin Animal ID',
        theme: ThemeData(
            useMaterial3: true,
            colorScheme:
                ColorScheme.fromSeed(seedColor: blue, surface: Colors.white),
            scaffoldBackgroundColor: surface,
            fontFamily: 'Roboto',
            appBarTheme: const AppBarTheme(
                backgroundColor: surface,
                foregroundColor: ink,
                elevation: 0,
                centerTitle: false),
            inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xffdce5e8))),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xffdce5e8))),
                contentPadding: const EdgeInsets.all(17)),
            filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                    backgroundColor: blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15)))),
            navigationBarTheme: const NavigationBarThemeData(
                backgroundColor: Colors.white,
                indicatorColor: Color(0xffd7f0f2))),
        home: const Workspace(),
      );
}

class Workspace extends StatefulWidget {
  const Workspace({super.key});
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  final registry = Registry();
  bool ready = false;
  String? error;
  int tab = 0;

  @override
  void initState() {
    super.initState();
    initialize();
  }

  Future<void> initialize() async {
    try {
      await registry.initialize();
      if (mounted) setState(() => ready = true);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  Future<void> openRegister() async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RegisterPage(registry: registry)));
    if (mounted) setState(() {});
  }

  Future<void> identify() async {
    if (registry.animals.isEmpty) {
      await openRegister();
      return;
    }
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => IdentifyPage(registry: registry)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return Scaffold(
          body: Center(
              child: error == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(30),
                      child: Text('Could not open the animal registry.\n$error',
                          textAlign: TextAlign.center))));
    }
    return Scaffold(
      appBar: AppBar(
          titleSpacing: 20,
          toolbarHeight: 74,
          title: Row(children: [
            Container(
                width: 45,
                height: 45,
                decoration: BoxDecoration(
                    color: blue, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.fingerprint_rounded,
                    color: Colors.white, size: 29)),
            const SizedBox(width: 12),
            const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Aavin Animal ID',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: ink)),
                  Text('LIVESTOCK BIOMETRICS',
                      style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.35,
                          fontWeight: FontWeight.w600,
                          color: muted)),
                ]),
          ]),
          actions: [
            IconButton(
                tooltip: 'About Animal ID',
                onPressed: () => showAbout(context),
                icon: const Icon(Icons.info_outline_rounded)),
            const SizedBox(width: 8)
          ]),
      body: IndexedStack(index: tab, children: [
        HomePage(
            registry: registry,
            register: openRegister,
            identify: identify,
            showRegistry: () => setState(() => tab = 1)),
        RegistryPage(registry: registry, register: openRegister),
        HistoryPage(registry: registry),
      ]),
      bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (value) => setState(() => tab = value),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home'),
            NavigationDestination(
                icon: Icon(Icons.badge_outlined),
                selectedIcon: Icon(Icons.badge_rounded),
                label: 'Animals'),
            NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history),
                label: 'History'),
          ]),
    );
  }
}

void showAbout(BuildContext context) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (context) => const Padding(
        padding: EdgeInsets.fromLTRB(24, 8, 24, 34),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Animal ID',
                  style: TextStyle(
                      fontSize: 23, fontWeight: FontWeight.bold, color: ink)),
              SizedBox(height: 12),
              Text(
                  'Muzzle biometric matching runs directly on this device. Animal records and photographs are stored locally. A match requires distinctive texture correspondences and consistent geometry.'),
              SizedBox(height: 16),
              Text('Reference image collection',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 6),
              Text(
                  'Muzzle Cow New Dataset, Wiriasto, Hartawan & Suksmadana (2023). Zenodo 7988559, CC BY 4.0. Photographs are resized for mobile use.'),
            ])));

class HomePage extends StatelessWidget {
  const HomePage(
      {super.key,
      required this.registry,
      required this.register,
      required this.identify,
      required this.showRegistry});
  final Registry registry;
  final VoidCallback register, identify, showRegistry;
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(
                    colors: [Color(0xff174957), Color(0xff136d7d)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                        color: Color(0xff7de1b5), shape: BoxShape.circle)),
                const SizedBox(width: 7),
                const Flexible(
                    child: Text('Offline identification ready',
                        style: TextStyle(
                            color: Color(0xffc9eced),
                            fontSize: 12,
                            fontWeight: FontWeight.w500)))
              ]),
              const SizedBox(height: 21),
              const Text('Identify livestock\nwith their unique muzzle.',
                  style: TextStyle(
                      fontSize: 28,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
              const SizedBox(height: 15),
              const Text('Secure biometric records for field teams',
                  style: TextStyle(color: Color(0xffd4e8eb), fontSize: 13)),
              const SizedBox(height: 24),
              FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: blue,
                      minimumSize: const Size(double.infinity, 52)),
                  onPressed: identify,
                  icon: const Icon(Icons.center_focus_strong_rounded),
                  label: const Text('Identify animal',
                      style: TextStyle(fontWeight: FontWeight.w700))),
            ])),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
              child: MetricCard(
                  icon: Icons.pets,
                  value: '${registry.animals.length}',
                  label: 'Registered animals')),
          const SizedBox(width: 12),
          Expanded(
              child: MetricCard(
                  icon: Icons.verified_user_outlined,
                  value:
                      '${registry.history.where((h) => h.status == 'matched').length}',
                  label: 'Verified scans'))
        ]),
        const SizedBox(height: 22),
        const Text('Quick actions',
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
        const SizedBox(height: 10),
        ActionTile(
            icon: Icons.person_add_alt_1_rounded,
            title: 'Register animal',
            subtitle: 'Create a biometric identity',
            onTap: register),
        const SizedBox(height: 10),
        ActionTile(
            icon: Icons.folder_shared_outlined,
            title: 'Animal registry',
            subtitle: 'Browse saved animal records',
            onTap: showRegistry),
        if (registry.animals.isEmpty) ...[
          const SizedBox(height: 20),
          const Notice(
              icon: Icons.lightbulb_outline,
              text:
                  'Register an animal with three or more clear muzzle photographs to begin identification.')
        ],
      ]);
}

class MetricCard extends StatelessWidget {
  const MetricCard(
      {super.key,
      required this.icon,
      required this.value,
      required this.label});
  final IconData icon;
  final String value, label;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(17),
      decoration: panel(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: teal, size: 24),
        const SizedBox(height: 12),
        Text(value,
            style: const TextStyle(
                fontSize: 29, fontWeight: FontWeight.w800, color: ink)),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: muted, fontSize: 12)),
      ]));
}

BoxDecoration panel() => BoxDecoration(
    color: Colors.white,
    border: Border.all(color: const Color(0xffe2e9eb)),
    borderRadius: BorderRadius.circular(19));

class ActionTile extends StatelessWidget {
  const ActionTile(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xffe2e9eb))),
      child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(children: [
                Container(
                    width: 49,
                    height: 49,
                    decoration: BoxDecoration(
                        color: const Color(0xffe6f4f3),
                        borderRadius: BorderRadius.circular(14)),
                    child: Icon(icon, color: teal)),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: ink)),
                      const SizedBox(height: 4),
                      Text(subtitle,
                          style: const TextStyle(color: muted, fontSize: 12))
                    ])),
                const Icon(Icons.chevron_right_rounded, color: muted),
              ]))));
}

class Notice extends StatelessWidget {
  const Notice({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: const Color(0xffe7f1f4),
          borderRadius: BorderRadius.circular(16)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: blue, size: 21),
        const SizedBox(width: 12),
        Expanded(
            child: Text(text,
                style: const TextStyle(color: ink, fontSize: 13, height: 1.4)))
      ]));
}

String formatDate(String date) {
  final time = DateTime.tryParse(date)?.toLocal();
  if (time == null) return date;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  return '${time.day} ${months[time.month - 1]} ${time.year}, ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
}

class RegistryPage extends StatelessWidget {
  const RegistryPage(
      {super.key, required this.registry, required this.register});
  final Registry registry;
  final VoidCallback register;
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          const Expanded(
              child: Text('Animal registry',
                  style: TextStyle(
                      fontSize: 25, fontWeight: FontWeight.w800, color: ink))),
          FilledButton.icon(
              onPressed: register,
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Register'))
        ]),
        const SizedBox(height: 15),
        if (registry.animals.isEmpty)
          const Notice(
              icon: Icons.folder_open,
              text:
                  'No animals registered yet. Create an identity using clear muzzle photographs.'),
        for (final a in registry.animals)
          Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: InkWell(
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => AnimalPage(animal: a))),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: panel(),
                      child: Row(children: [
                        RoundedPhoto(
                            path: a.photos.first, width: 72, height: 72),
                        const SizedBox(width: 14),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(a.label,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: ink,
                                      fontSize: 17)),
                              const SizedBox(height: 4),
                              Text(a.id,
                                  style: const TextStyle(
                                      fontSize: 11, color: muted)),
                              const SizedBox(height: 4),
                              Text('${a.photos.length} muzzle references',
                                  style: const TextStyle(
                                      color: teal,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600))
                            ])),
                        const Icon(Icons.chevron_right, color: muted),
                      ])))),
      ]);
}

class RoundedPhoto extends StatelessWidget {
  const RoundedPhoto({super.key, required this.path, this.width, this.height});
  final String path;
  final double? width, height;
  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: Image.file(File(path),
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
              width: width,
              height: height,
              color: surface,
              child: const Icon(Icons.image_not_supported_outlined))));
}

class AnimalPage extends StatelessWidget {
  const AnimalPage({super.key, required this.animal});
  final Animal animal;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Animal profile')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        RoundedPhoto(path: animal.photos.first, height: 230),
        const SizedBox(height: 20),
        Text(animal.label,
            style: const TextStyle(
                fontSize: 29, color: ink, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(animal.id, style: const TextStyle(color: muted)),
        const SizedBox(height: 16),
        Container(
            decoration: panel(),
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              detail(
                  'Breed', animal.breed.isEmpty ? 'Unspecified' : animal.breed),
              detail('Village / location',
                  animal.village.isEmpty ? 'Unspecified' : animal.village),
              detail('Registered', formatDate(animal.registeredAt)),
              detail('Biometric reference images', '${animal.photos.length}')
            ])),
        const SizedBox(height: 22),
        const Text('Muzzle references',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final photo in animal.photos)
            RoundedPhoto(path: photo, width: 100, height: 100)
        ]),
      ]));
}

Widget detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
          child:
              Text(label, style: const TextStyle(color: muted, fontSize: 13))),
      Expanded(
          child: Text(value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600, color: ink)))
    ]));

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.registry});
  final Registry registry;
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(20), children: [
        const Text('Verification history',
            style: TextStyle(
                fontSize: 25, fontWeight: FontWeight.w800, color: ink)),
        const SizedBox(height: 15),
        if (registry.history.isEmpty)
          const Notice(
              icon: Icons.history,
              text:
                  'Identification attempts will appear here with their outcomes and times.'),
        for (final event in registry.history)
          Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(15),
              decoration: panel(),
              child: Row(children: [
                Icon(
                    event.status == 'matched'
                        ? Icons.verified_rounded
                        : Icons.info_outline,
                    color: event.status == 'matched' ? teal : muted),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          registry.animalById(event.animalId)?.label ??
                              statusLabel(event.status),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: ink)),
                      const SizedBox(height: 4),
                      Text(formatDate(event.timestamp),
                          style: const TextStyle(fontSize: 12, color: muted))
                    ])),
                Text('${event.inliers} points',
                    style: const TextStyle(fontSize: 12, color: muted)),
              ])),
      ]);
}

String statusLabel(String status) => switch (status) {
      'matched' => 'Identity verified',
      'uncertain' => 'More evidence needed',
      'retake' => 'Image quality too low',
      _ => 'No reliable match'
    };

Future<String?> choosePhoto(BuildContext context, Registry registry) async {
  final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
          child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Add muzzle photograph',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 21,
                            color: ink)),
                    const SizedBox(height: 14),
                    ActionTile(
                        icon: Icons.camera_alt_outlined,
                        title: 'Take a photograph',
                        subtitle: 'Use the device camera',
                        onTap: () => Navigator.pop(context, 'camera')),
                    const SizedBox(height: 9),
                    ActionTile(
                        icon: Icons.photo_library_outlined,
                        title: 'Upload photograph',
                        subtitle: 'Choose an existing image',
                        onTap: () => Navigator.pop(context, 'gallery')),
                    const SizedBox(height: 9),
                    ActionTile(
                        icon: Icons.collections_bookmark_outlined,
                        title: 'Reference image collection',
                        subtitle: 'Public cattle muzzle photographs',
                        onTap: () => Navigator.pop(context, 'library')),
                  ]))));
  if (choice == null || !context.mounted) return null;
  Uint8List? bytes;
  if (choice == 'library') {
    final asset = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const LibraryPage()));
    if (asset != null) {
      bytes = (await rootBundle.load(asset)).buffer.asUint8List();
    }
  } else {
    final image = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 94);
    if (image != null) bytes = await image.readAsBytes();
  }
  if (bytes == null || !context.mounted) return null;
  final decoded = im.decodeImage(bytes);
  if (decoded == null) {
    throw FormatException(
        'This image format could not be opened. Try a JPEG or PNG photograph.');
  }
  final oriented = im.bakeOrientation(decoded);
  if (!context.mounted) return null;
  final cropped = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(builder: (_) => CropPage(image: oriented)));
  if (cropped == null) return null;
  return registry.temporaryPhoto(cropped);
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late final Future<List<dynamic>> data = rootBundle
      .loadString('assets/reference/library.json')
      .then((text) => jsonDecode(text) as List<dynamic>);
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Reference image collection')),
      body: FutureBuilder<List<dynamic>>(
          future: data,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text('${snapshot.error}'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(padding: const EdgeInsets.all(20), children: [
              const Notice(
                  icon: Icons.info_outline,
                  text:
                      'Photographs from the public Muzzle Cow New Dataset. Choose different photographs of the same animal when registering and identifying.'),
              const SizedBox(height: 20),
              for (final entry in snapshot.data!) ...[
                Text('Animal ${entry['label']}',
                    style: const TextStyle(
                        fontSize: 17, color: ink, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final entryPhoto in entry['images'] as List)
                    InkWell(
                        onTap: () =>
                            Navigator.pop(context, entryPhoto['asset']),
                        child: SizedBox(
                            width: 103,
                            child: Column(children: [
                              ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.asset(entryPhoto['asset'],
                                      width: 103,
                                      height: 82,
                                      fit: BoxFit.cover)),
                              const SizedBox(height: 3),
                              Text(entryPhoto['label'],
                                  style: const TextStyle(
                                      fontSize: 11, color: muted))
                            ])))
                ]),
                const SizedBox(height: 20)
              ],
            ]);
          }));
}

class CropPage extends StatefulWidget {
  const CropPage({super.key, required this.image});
  final im.Image image;
  @override
  State<CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<CropPage> {
  double width = 1, height = 1, x = .5, y = .5;
  late final Uint8List preview =
      Uint8List.fromList(im.encodeJpg(widget.image, quality: 87));
  Rect get rect =>
      Rect.fromCenter(center: Offset(x, y), width: width, height: height);
  void clampCenter() {
    x = x.clamp(width / 2, 1 - width / 2);
    y = y.clamp(height / 2, 1 - height / 2);
  }

  void crop() {
    final r = rect;
    var result = im.copyCrop(widget.image,
        x: (r.left * widget.image.width).floor(),
        y: (r.top * widget.image.height).floor(),
        width: (r.width * widget.image.width).floor(),
        height: (r.height * widget.image.height).floor());
    if (result.width > 1000 || result.height > 1000) {
      result = im.copyResize(result,
          width: result.width >= result.height ? 1000 : null,
          height: result.height > result.width ? 1000 : null);
    }
    Navigator.pop(
        context, Uint8List.fromList(im.encodeJpg(result, quality: 96)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Frame the muzzle')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        const Text(
            'Keep the visible muzzle inside the frame. Adjust the selection to remove eyes, ears and background.',
            style: TextStyle(color: muted, height: 1.5)),
        const SizedBox(height: 18),
        AspectRatio(
            aspectRatio: widget.image.width / widget.image.height,
            child: LayoutBuilder(
                builder: (context, bounds) => GestureDetector(
                    onPanUpdate: (event) => setState(() {
                          x += event.delta.dx / bounds.maxWidth;
                          y += event.delta.dy / bounds.maxHeight;
                          clampCenter();
                        }),
                    child: Stack(fit: StackFit.expand, children: [
                      Image.memory(preview, fit: BoxFit.fill),
                      CustomPaint(painter: _CropPainter(rect))
                    ])))),
        const SizedBox(height: 20),
        const Text('Selection width',
            style: TextStyle(fontWeight: FontWeight.w600)),
        Slider(
            value: width,
            min: .25,
            onChanged: (v) => setState(() {
                  width = v;
                  clampCenter();
                })),
        const Text('Selection height',
            style: TextStyle(fontWeight: FontWeight.w600)),
        Slider(
            value: height,
            min: .25,
            onChanged: (v) => setState(() {
                  height = v;
                  clampCenter();
                })),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: crop,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Use muzzle image')),
      ]));
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.rect);
  final Rect rect;
  @override
  void paint(Canvas canvas, Size size) {
    final frame = Rect.fromLTRB(rect.left * size.width, rect.top * size.height,
        rect.right * size.width, rect.bottom * size.height);
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(frame);
    canvas.drawPath(path, Paint()..color = const Color(0x99000000));
    canvas.drawRect(
        frame,
        Paint()
          ..color = const Color(0xff65eacb)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(covariant _CropPainter oldDelegate) =>
      oldDelegate.rect != rect;
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.registry});
  final Registry registry;
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final form = GlobalKey<FormState>();
  final label = TextEditingController(),
      breed = TextEditingController(),
      village = TextEditingController();
  final photos = <String>[];
  bool busy = false;
  @override
  void dispose() {
    label.dispose();
    breed.dispose();
    village.dispose();
    super.dispose();
  }

  void notify(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> add() async {
    setState(() => busy = true);
    try {
      final image = await choosePhoto(context, widget.registry);
      if (image == null) return;
      final quality = await widget.registry.inspect(image);
      if ((quality['points'] as num) < 25) {
        notify(
            'Insufficient visible muzzle texture. Please capture a clearer image.');
        return;
      }
      final resultBytes = await File(image).readAsBytes();
      for (final old in photos) {
        final oldBytes = await File(old).readAsBytes();
        if (_sameBytes(resultBytes, oldBytes)) {
          notify('Choose a different photograph of this animal.');
          return;
        }
      }
      if (!mounted) return;
      setState(() => photos.add(image));
    } catch (e) {
      notify('Could not add image. $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool _sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> save() async {
    if (!form.currentState!.validate() || photos.length < 3) {
      notify(
          'Add an animal label and at least three distinct muzzle photographs.');
      return;
    }
    setState(() => busy = true);
    try {
      for (var i = 0; i < photos.length; i++) {
        final peers = [
          for (var j = 0; j < photos.length; j++)
            if (i != j) {'animalId': 'enrollment', 'path': photos[j]}
        ];
        final consistency = await widget.registry.compare(photos[i], peers);
        if (consistency.inliers < 8) {
          notify(
              'Photo ${i + 1} could not be linked to the other muzzle photographs. Replace it with a clearer view of the same animal.');
          return;
        }
      }
      if (widget.registry.animals.isNotEmpty) {
        for (final photo in photos) {
          final result = await widget.registry.recognize(photo);
          if (result.status == 'matched') {
            final existing = widget.registry.animalById(result.animalId);
            if (!mounted) return;
            await showDialog<void>(
                context: context,
                builder: (_) => AlertDialog(
                        title: const Text('Existing animal detected'),
                        content: Text(
                            'The muzzle matches ${existing?.label ?? result.animalId}. Review the existing animal record before creating a second identity.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Close'))
                        ]));
            return;
          }
        }
      }
      final animal = await widget.registry.register(
          label.text.trim(), breed.text.trim(), village.text.trim(), photos);
      if (!mounted) return;
      await Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => AnimalPage(animal: animal)));
    } catch (e) {
      notify('Could not register animal. $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Register animal')),
      body: Form(
          key: form,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            const Text('Animal information',
                style: TextStyle(
                    fontSize: 22, color: ink, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            TextFormField(
                controller: label,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Animal label or name',
                    prefixIcon: Icon(Icons.pets)),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Enter an animal label' : null),
            const SizedBox(height: 12),
            TextFormField(
                controller: breed,
                decoration: const InputDecoration(
                    labelText: 'Breed (optional)',
                    prefixIcon: Icon(Icons.category_outlined))),
            const SizedBox(height: 12),
            TextFormField(
                controller: village,
                decoration: const InputDecoration(
                    labelText: 'Village / location (optional)',
                    prefixIcon: Icon(Icons.location_on_outlined))),
            const SizedBox(height: 25),
            Row(children: [
              const Expanded(
                  child: Text('Muzzle photographs',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: ink))),
              Text('${photos.length}/5',
                  style:
                      const TextStyle(fontWeight: FontWeight.w700, color: teal))
            ]),
            const SizedBox(height: 8),
            const Notice(
                icon: Icons.camera_alt_outlined,
                text:
                    'Add 3–5 clear photos of the same animal, with slight changes in angle and distance.'),
            const SizedBox(height: 14),
            Wrap(spacing: 9, runSpacing: 9, children: [
              for (var i = 0; i < photos.length; i++)
                Stack(children: [
                  RoundedPhoto(path: photos[i], width: 95, height: 95),
                  Positioned(
                      right: 0,
                      top: 0,
                      child: IconButton(
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                              backgroundColor: Colors.white),
                          onPressed: busy
                              ? null
                              : () => setState(() => photos.removeAt(i)),
                          icon: const Icon(Icons.close, size: 16)))
                ]),
              if (photos.length < 5)
                GestureDetector(
                    onTap: busy ? null : add,
                    child: Container(
                        width: 95,
                        height: 95,
                        decoration: BoxDecoration(
                            color: const Color(0xffe4f0f3),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: const Color(0xffa7cbcf))),
                        child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo_outlined, color: blue),
                              SizedBox(height: 6),
                              Text('Add photo',
                                  style: TextStyle(
                                      color: blue,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600))
                            ])))
            ]),
            const SizedBox(height: 26),
            FilledButton.icon(
                onPressed: busy ? null : save,
                icon: busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.fingerprint),
                label: Text(
                    busy ? 'Processing...' : 'Register biometric identity')),
          ])));
}

class IdentifyPage extends StatefulWidget {
  const IdentifyPage({super.key, required this.registry});
  final Registry registry;
  @override
  State<IdentifyPage> createState() => _IdentifyPageState();
}

class _IdentifyPageState extends State<IdentifyPage> {
  String? photo;
  MatchResult? result;
  bool busy = false;
  Future<void> select() async {
    setState(() => busy = true);
    try {
      final path = await choosePhoto(context, widget.registry);
      if (path == null) return;
      if (!mounted) return;
      setState(() {
        photo = path;
        result = null;
      });
      final match = await widget.registry.recognize(path);
      await widget.registry.record(match);
      if (mounted) setState(() => result = match);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Identification could not complete. $e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final match = result;
    final animal = match?.status == 'matched'
        ? widget.registry.animalById(match?.animalId)
        : null;
    return Scaffold(
        appBar: AppBar(title: const Text('Identify animal')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          if (photo == null)
            Container(
                height: 230,
                decoration: panel(),
                child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.center_focus_strong, color: blue, size: 72),
                      SizedBox(height: 12),
                      Text('Capture the animal’s muzzle',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: ink)),
                      SizedBox(height: 7),
                      Text('Keep the muzzle clear and in focus',
                          style: TextStyle(color: muted))
                    ]))
          else
            RoundedPhoto(path: photo!, height: 230),
          const SizedBox(height: 18),
          if (busy)
            const Column(children: [
              LinearProgressIndicator(),
              SizedBox(height: 12),
              Text('Analyzing muzzle texture and comparing identities…',
                  textAlign: TextAlign.center, style: TextStyle(color: muted)),
              SizedBox(height: 15)
            ]),
          if (match != null) ...[
            Container(
                padding: const EdgeInsets.all(19),
                decoration: BoxDecoration(
                    color: animal != null
                        ? const Color(0xffe3f5eb)
                        : const Color(0xfffff3df),
                    borderRadius: BorderRadius.circular(20)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(
                            animal != null
                                ? Icons.verified_rounded
                                : Icons.info_outline_rounded,
                            color:
                                animal != null ? teal : const Color(0xff9a6118),
                            size: 31),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text(statusLabel(match.status),
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: animal != null
                                        ? teal
                                        : const Color(0xff8b5415))))
                      ]),
                      const SizedBox(height: 12),
                      if (animal != null) ...[
                        Text(animal.label,
                            style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: ink)),
                        const SizedBox(height: 4),
                        Text(animal.id, style: const TextStyle(color: muted)),
                        const SizedBox(height: 10),
                        Text(
                            '${match.inliers} consistent matching texture points',
                            style: const TextStyle(color: ink))
                      ] else
                        Text(
                            match.status == 'uncertain'
                                ? 'The evidence is ambiguous. Capture another clear angle before associating this animal with its record.'
                                : match.status == 'retake'
                                    ? 'Too few usable texture points were detected. Move closer and keep the muzzle in focus.'
                                    : 'The image could not be reliably associated with any registered animal. Verify the capture or register the animal.',
                            style: const TextStyle(color: ink, height: 1.4)),
                    ])),
            if (animal != null && match.referencePath != null) ...[
              const SizedBox(height: 20),
              const Text('Biometric comparison',
                  style: TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: Column(children: [
                  RoundedPhoto(path: photo!, height: 130),
                  const SizedBox(height: 7),
                  const Text('Current capture', style: TextStyle(color: muted))
                ])),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(children: [
                  RoundedPhoto(path: match.referencePath!, height: 130),
                  const SizedBox(height: 7),
                  const Text('Registered muzzle',
                      style: TextStyle(color: muted))
                ]))
              ]),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => AnimalPage(animal: animal))),
                  icon: const Icon(Icons.badge_outlined),
                  label: const Text('Open animal profile'))
            ],
            const SizedBox(height: 18),
          ],
          FilledButton.icon(
              onPressed: busy ? null : select,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(photo == null
                  ? 'Choose muzzle photograph'
                  : 'Scan another image')),
          const SizedBox(height: 12),
          const Notice(
              icon: Icons.lock_outline_rounded,
              text:
                  'Matching takes place on this device. A low-evidence result requires a fresh capture.'),
        ]));
  }
}
