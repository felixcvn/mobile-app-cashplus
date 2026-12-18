import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'auth.dart';
import 'native.dart';
import 'sync.dart';
import 'ui/auth.dart';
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
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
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
      backend: auth.configured ? FirestoreBackend(FirebaseFirestore.instance) : null,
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
            title: 'Cash+',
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
    const scheme = ColorScheme.dark(
      primary: kCyan,
      onPrimary: kPaper,
      secondary: kViolet,
      onSecondary: kPaper,
      error: kDanger,
      onError: kPaper,
      surface: Color(0xFF161617),
      onSurface: kInk,
    );

    return MaterialApp(
      title: 'Cash+',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: scheme,
        scaffoldBackgroundColor: kPaper,
        splashFactory: InkSparkle.splashFactory,
        textTheme: const TextTheme(
          headlineMedium: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.9, color: kInk),
          headlineSmall: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5, color: kInk),
          titleLarge: TextStyle(fontWeight: FontWeight.w700, color: kInk),
          titleMedium: TextStyle(fontWeight: FontWeight.w700, color: kInk),
          bodyMedium: TextStyle(color: kInk),
          bodySmall: TextStyle(color: kMuted),
        ),
        iconTheme: const IconThemeData(color: kInk),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          foregroundColor: kInk,
        ),
        dividerColor: kLine,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.06),
          hintStyle: TextStyle(color: kMuted.withValues(alpha: 0.7)),
          labelStyle: const TextStyle(color: kMuted),
          prefixIconColor: kMuted,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: kCyan, width: 1.4),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: kCyan,
            foregroundColor: kPaper,
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: kInk,
            side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: kCyan),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) return kCyan.withValues(alpha: 0.18);
              return Colors.white.withValues(alpha: 0.04);
            }),
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              return states.contains(WidgetState.selected) ? kInk : kMuted;
            }),
            side: WidgetStatePropertyAll(BorderSide(color: Colors.white.withValues(alpha: 0.14))),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF232325),
          contentTextStyle: const TextStyle(color: kInk),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0xFF1A1A1C),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          titleTextStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: kInk),
          contentTextStyle: const TextStyle(fontSize: 14, height: 1.5, color: kMuted),
        ),
      ),
      home: ListenableBuilder(
        listenable: Listenable.merge([auth, repo]),
        builder: (context, _) {
          if (auth.initializing || repo.loading) return const SplashScreen();
          if (!auth.configured) return AuthSetupScreen(bootError: auth.bootError);
          if (auth.user == null) return AuthScreen(auth: auth);
          if (!repo.onboarded) return OnboardingScreen(repo: repo);
          return HomeShell(repo: repo, auth: auth, sync: sync);
        },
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

  /// Built once so switching tabs only changes IndexedStack.index; the four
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
        builder: (_, __) => HistoryScreen(repo: repo),
      ),
      ListenableBuilder(
        listenable: Listenable.merge([repo, widget.auth, widget.sync]),
        builder: (_, __) => SettingsScreen(
          repo: repo,
          auth: widget.auth,
          sync: widget.sync,
        ),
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
      MaterialPageRoute(builder: (_) => TransactionEditScreen(repo: widget.repo)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final showFab = _index == 1 || _index == 2;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: Stack(
        children: [
          const Positioned.fill(child: AuroraBackground()),
          SafeArea(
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
          Positioned(
            right: 20,
            bottom: 118,
            child: IgnorePointer(
              ignoring: !showFab,
              child: AnimatedOpacity(
                opacity: showFab ? 1 : 0,
                duration: const Duration(milliseconds: 140),
                child: AnimatedScale(
                  scale: showFab ? 1 : 0.85,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  child: _GlassFab(onTap: _openManual),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 10),
              child: RepaintBoundary(
                child: LiquidGlassNav(
                  selectedIndex: _index,
                  pendingCount: repo.pending.length,
                  onTap: _openTab,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LiquidGlassNav extends StatefulWidget {
  const LiquidGlassNav({
    super.key,
    required this.selectedIndex,
    required this.pendingCount,
    required this.onTap,
  });

  final int selectedIndex;
  final int pendingCount;
  final ValueChanged<int> onTap;

  @override
  State<LiquidGlassNav> createState() => _LiquidGlassNavState();
}

class _LiquidGlassNavState extends State<LiquidGlassNav> with SingleTickerProviderStateMixin {
  static const _items = [
    (Icons.grid_view_rounded, 'Beranda'),
    (Icons.receipt_long_rounded, 'Tinjau'),
    (Icons.history_rounded, 'Riwayat'),
    (Icons.tune_rounded, 'Atur'),
  ];

  // Tuned for iOS-style liquid spring: quick launch, gentle overshoot settle.
  static const _spring = SpringDescription(mass: 1.0, stiffness: 320.0, damping: 21.0);

  late final AnimationController _ctrl;
  int? _pressed;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController.unbounded(vsync: this, value: widget.selectedIndex.toDouble());
  }

  @override
  void didUpdateWidget(covariant LiquidGlassNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _springTo(widget.selectedIndex.toDouble());
    }
  }

  void _springTo(double target) {
    final sim = SpringSimulation(_spring, _ctrl.value, target, _ctrl.velocity);
    _ctrl.animateWith(sim);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(32);
    // Frosted opaque gradient instead of BackdropFilter: the nav sits over
    // content that changes on every tab switch, so a real blur there forced a
    // full-width GPU blur pass on every animation frame.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF262628), Color(0xFF121213)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = _items.length;
          final slotW = constraints.maxWidth / count;
          return SizedBox(
            height: 54,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Sliding liquid-glass droplet that stretches with velocity.
                // No RepaintBoundary wrapper here: Positioned must stay a direct
                // child of Stack. The nav itself is already a repaint boundary.
                AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, _) {
                    final pos = _ctrl.value.clamp(-0.15, count - 0.85);
                    final speed = _ctrl.velocity.abs();
                    // Stretch horizontally and compress slightly vertically while gliding.
                    final stretch = (speed * 0.022).clamp(0.0, 0.22);
                    final scaleX = 1.0 + stretch + (_pressed != null ? 0.03 : 0.0);
                    final scaleY = (1.0 - stretch * 0.28).clamp(0.90, 1.03);
                    final left = pos * slotW + 2;
                    return Positioned(
                      left: left,
                      top: 0,
                      bottom: 0,
                      width: slotW - 4,
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
                        child: const _LiquidDroplet(),
                      ),
                    );
                  },
                ),
                RepaintBoundary(
                  child: Row(
                    children: [
                      for (var i = 0; i < count; i++)
                        Expanded(
                          child: _NavItem(
                            icon: _items[i].$1,
                            label: _items[i].$2,
                            selected: widget.selectedIndex == i,
                            pressed: _pressed == i,
                            badge: i == 1 ? widget.pendingCount : 0,
                            onHighlight: (v) => setState(() => _pressed = v ? i : null),
                            onTap: () => widget.onTap(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LiquidDroplet extends StatelessWidget {
  const _LiquidDroplet();

  @override
  Widget build(BuildContext context) {
    // Static styling only: no per-frame animated shadow/glow blur.
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: Colors.white.withValues(alpha: 0.34), width: 1.1),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.26),
            Colors.white.withValues(alpha: 0.10),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          height: 16,
          margin: const EdgeInsets.fromLTRB(6, 2, 6, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.24),
                Colors.white.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.pressed,
    required this.badge,
    required this.onHighlight,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool pressed;
  final int badge;
  final ValueChanged<bool> onHighlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scale = pressed ? 0.90 : (selected ? 1.07 : 1.0);
    return Semantics(
      button: true,
      selected: selected,
      label: badge > 0 ? '$label, $badge menunggu' : label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(25),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          onHighlightChanged: onHighlight,
          onTap: onTap,
          child: Center(
            child: AnimatedScale(
              scale: scale,
              duration: const Duration(milliseconds: 170),
              curve: Curves.easeOutCubic,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        transform: Matrix4.translationValues(0, selected ? -1.0 : 0.0, 0),
                        child: Icon(
                          icon,
                          size: 21,
                          color: selected ? Colors.white : kMuted.withValues(alpha: 0.8),
                        ),
                      ),
                      if (badge > 0)
                        Positioned(
                          right: -9,
                          top: -6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            constraints: const BoxConstraints(minWidth: 15),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(99),
                              gradient: const LinearGradient(colors: [kCyan, kViolet]),
                            ),
                            child: Text(
                              badge > 9 ? '9+' : '$badge',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: kPaper,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? Colors.white : kMuted.withValues(alpha: 0.8),
                    ),
                    child: Text(label),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassFab extends StatelessWidget {
  const _GlassFab({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Catat transaksi manual',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: const Color(0xFF1C1C1E).withValues(alpha: 0.92),
              border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
              gradient: LinearGradient(
                colors: [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0.05)],
              ),
              boxShadow: [BoxShadow(color: Colors.white.withValues(alpha: 0.10), blurRadius: 18, offset: const Offset(0, 8))],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, size: 18, color: kInk),
                SizedBox(width: 6),
                Text('Catat', style: TextStyle(fontWeight: FontWeight.w700, color: kInk)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
