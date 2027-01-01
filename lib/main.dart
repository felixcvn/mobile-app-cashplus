import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth.dart';
import 'native.dart';
import 'sync.dart';
import 'ui/auth.dart';
import 'ui/bills.dart';
import 'ui/common.dart';
import 'ui/dashboard.dart';
import 'ui/history.dart';
import 'ui/onboarding.dart';
import 'ui/review.dart';
import 'ui/settings.dart';
import 'ui/splash.dart';
import 'ui/transaction_edit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CashBootstrap());
}

/// Shows the animated splash while Firebase/auth boot runs, then hands off to
/// [RapiCashApp]. Keeps the splash visible for at least [SplashScreen.duration].
class CashBootstrap extends StatefulWidget {
  const CashBootstrap({super.key});

  @override
  State<CashBootstrap> createState() => _CashBootstrapState();
}

class _CashBootstrapState extends State<CashBootstrap> {
  AuthController? _auth;
  AppRepository? _repo;
  SyncController? _sync;

  @override
  void initState() {
    super.initState();
    // Start the splash timer once the splash frame is actually on screen, so a
    // slow cold start never eats the animation.
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  bool _booted = false;

  Future<void> _boot() async {
    if (_booted) return;
    _booted = true;
    final minSplash = Future<void>.delayed(SplashScreen.duration);
    final auth = await AuthController.boot();
    await minSplash;
    if (!mounted) {
      auth.dispose();
      return;
    }
    final repo = AppRepository();
    final sync = SyncController(
      repo: repo,
      auth: auth,
      backend: auth.configured
          ? FirestoreBackend(FirebaseFirestore.instance)
          : null,
    );
    repo.onLocalChange = () => unawaited(sync.syncNow());
    setState(() {
      _auth = auth;
      _repo = repo;
      _sync = sync;
    });
  }

  @override
  void dispose() {
    // Once RapiCashApp is mounted it owns/disposes these.
    if (_sync == null) {
      _auth?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = _repo;
    final auth = _auth;
    final sync = _sync;
    final Widget child = (repo == null || auth == null || sync == null)
        ? const MaterialApp(
            key: ValueKey('splash'),
            title: 'Tilik',
            debugShowCheckedModeBanner: false,
            home: SplashScreen(),
          )
        : RapiCashApp(
            key: const ValueKey('app'),
            repo: repo,
            auth: auth,
            sync: sync,
          );
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: child,
    );
  }
}

class RapiCashApp extends StatefulWidget {
  const RapiCashApp({
    super.key,
    required this.repo,
    required this.auth,
    required this.sync,
  });

  final AppRepository repo;
  final AuthController auth;
  final SyncController sync;

  @override
  State<RapiCashApp> createState() => _RapiCashAppState();
}

class _RapiCashAppState extends State<RapiCashApp> with WidgetsBindingObserver {
  String? _syncedUid;

  AppRepository get repo => widget.repo;
  AuthController get auth => widget.auth;
  SyncController get sync => widget.sync;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    auth.addListener(_onAuthChanged);
    repo.refresh();
    // If Firebase restored a session before the first frame, start syncing.
    Future.microtask(_onAuthChanged);
  }

  @override
  void dispose() {
    auth.removeListener(_onAuthChanged);
    WidgetsBinding.instance.removeObserver(this);
    repo.dispose();
    auth.dispose();
    sync.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    final uid = auth.user?.uid;
    if (uid == null) {
      _syncedUid = null;
      return;
    }
    if (uid == _syncedUid) return;
    _syncedUid = uid;
    unawaited(sync.syncNow());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // FR-01: re-check permission when returning from Settings; retry pending sync.
    if (state == AppLifecycleState.resumed && !repo.loading) {
      repo.refresh();
      if (auth.user != null) unawaited(sync.syncNow());
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = _scheme(Brightness.light);
    final dark = _scheme(Brightness.dark);

    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) => MaterialApp(
        title: 'Tilik',
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(scheme),
        darkTheme: _buildTheme(dark),
        themeMode: switch (repo.themeMode) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        home: ListenableBuilder(
          listenable: Listenable.merge([auth, repo]),
          builder: (context, _) {
            if (auth.initializing || repo.loading) return const SplashScreen();
            if (!auth.configured)
              return AuthSetupScreen(bootError: auth.bootError);
            if (auth.user == null) return AuthScreen(auth: auth);
            if (!repo.onboarded) return OnboardingScreen(repo: repo);
            return HomeShell(repo: repo, auth: auth, sync: sync);
          },
        ),
      ),
    );
  }

  /// One palette, two grounds. Coloured blocks keep their fill in both
  /// themes; only the ground and the ink swap.
  static ColorScheme _scheme(Brightness b) {
    final light = b == Brightness.light;
    final ink = light ? kInk : kPaper;
    final ground = light ? kPaper : const Color(0xFF15151A);
    return ColorScheme(
      brightness: b,
      primary: kHighlight,
      onPrimary: kInk,
      secondary: kIncome,
      onSecondary: kPaper,
      error: kDanger,
      onError: kPaper,
      surface: ground,
      onSurface: ink,
      onSurfaceVariant: light ? kMuted : const Color(0xFFB9B3A6),
      outline: ink,
      surfaceContainerHighest: ground,
    );
  }

  ThemeData _buildTheme(ColorScheme scheme) {
    final ink = scheme.onSurface;
    final ground = scheme.surface;
    final muted = scheme.onSurfaceVariant;
    OutlineInputBorder field(BorderSide side) =>
        OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: side);
    final square = const RoundedRectangleBorder(
      borderRadius: BorderRadius.zero,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: ground,
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
          color: ink,
        ),
        headlineSmall: TextStyle(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: ink,
        ),
        titleLarge: TextStyle(fontWeight: FontWeight.w700, color: ink),
        titleMedium: TextStyle(fontWeight: FontWeight.w700, color: ink),
        bodyMedium: TextStyle(color: ink, fontSize: 13.5, height: 1.35),
        bodySmall: TextStyle(color: muted, fontSize: 12),
      ),
      iconTheme: IconThemeData(color: ink),
      appBarTheme: AppBarTheme(
        backgroundColor: ground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: ink,
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
      dividerColor: ink,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ground,
        hintStyle: TextStyle(color: muted),
        labelStyle: TextStyle(color: muted),
        prefixIconColor: muted,
        border: field(BorderSide(color: ink)),
        enabledBorder: field(BorderSide(color: ink)),
        focusedBorder: field(BorderSide(color: ink, width: kBorder)),
        errorBorder: field(BorderSide(color: kDanger, width: 2)),
        focusedErrorBorder: field(BorderSide(color: kDanger, width: kBorder)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: kInk,
          foregroundColor: kPaper,
          minimumSize: const Size(48, 52),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
          shape: square,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: ground,
          foregroundColor: ink,
          minimumSize: const Size(48, 52),
          side: BorderSide(color: ink, width: kBorder),
          shape: square,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: ink),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? kHighlight : ground,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? kInk : ink,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: ink, width: 2)),
          shape: WidgetStatePropertyAll(square),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: kInk,
        contentTextStyle: const TextStyle(color: kPaper),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: ink, width: kBorder),
        ),
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
        contentTextStyle: TextStyle(fontSize: 14, height: 1.5, color: muted),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: ground,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: kInk,
        indicatorColor: kHighlight,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: states.contains(WidgetState.selected) ? kHighlight : kPaper,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected) ? kInk : kPaper,
          ),
        ),
        indicatorShape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.repo,
    required this.auth,
    required this.sync,
  });

  final AppRepository repo;
  final AuthController auth;
  final SyncController sync;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// Built once so switching tabs only changes IndexedStack.index; the five
  /// screens (and their scroll positions) are never reconstructed on a tap.
  late final List<Widget> _tabs;

  @override
  void initState() {
    super.initState();
    final repo = widget.repo;
    _tabs = [
      ListenableBuilder(
        listenable: repo,
        builder: (_, __) => DashboardScreen(
          repo: repo,
          onOpenReview: () => _openTab(1),
          onOpenTab: _openTab,
        ),
      ),
      ListenableBuilder(
        listenable: repo,
        builder: (_, __) => ReviewScreen(repo: repo),
      ),
      ListenableBuilder(
        listenable: repo,
        builder: (_, __) => BillsScreen(repo: repo),
      ),
      ListenableBuilder(
        listenable: repo,
        builder: (_, __) => HistoryScreen(repo: repo),
      ),
      ListenableBuilder(
        listenable: Listenable.merge([repo, widget.auth, widget.sync]),
        builder: (_, __) =>
            SettingsScreen(repo: repo, auth: widget.auth, sync: widget.sync),
      ),
    ];
    repo.addListener(_onRepoChanged);
    if (NativeApi.supported) unawaited(NativeApi.requestPostNotifications());
  }

  @override
  void dispose() {
    widget.repo.removeListener(_onRepoChanged);
    super.dispose();
  }

  void _onRepoChanged() {
    // Only the nav badge needs repo changes; tabs listen to repo themselves.
    if (mounted) setState(() {});
  }

  void _openTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  void _openManual() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TransactionEditScreen(repo: widget.repo),
      ),
    );
  }

  void _openBill() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => BillEditScreen(repo: widget.repo)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final showFab = _index == 1 || _index == 2 || _index == 3;
    final isBills = _index == 2;
    final pending = repo.pending.length;
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget review(IconData icon) => pending > 0
        ? Badge.count(count: pending, child: Icon(icon))
        : Icon(icon);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: kInk,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _index,
            children: [
              for (var i = 0; i < _tabs.length; i++)
                RepaintBoundary(
                  child: TickerMode(enabled: _index == i, child: _tabs[i]),
                ),
            ],
          ),
        ),
        floatingActionButton: showFab
            ? Padding(
                // Room for the hard shadow.
                padding: const EdgeInsets.only(
                  right: kShadowOffset,
                  bottom: kShadowOffset,
                ),
                child: FloatingActionButton.extended(
                  heroTag: 'primary',
                  backgroundColor: kHighlight,
                  foregroundColor: kInk,
                  elevation: 0,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.zero,
                    side: BorderSide(color: kInk, width: kBorder),
                  ),
                  onPressed: isBills ? _openBill : _openManual,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(
                    isBills ? 'Tambah' : 'Catat',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              )
            : null,
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: kHighlight, width: kBorder),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _openTab,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: review(Icons.fact_check_outlined),
                selectedIcon: review(Icons.fact_check_rounded),
                label: 'Tinjau',
              ),
              const NavigationDestination(
                icon: Icon(Icons.event_repeat_outlined),
                selectedIcon: Icon(Icons.event_repeat_rounded),
                label: 'Cicilan',
              ),
              const NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history_rounded),
                label: 'Riwayat',
              ),
              const NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune_rounded),
                label: 'Atur',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
