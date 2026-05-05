import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MedifyApp());
}

// ─────────────────────────────────────────────
// MODELS
// ─────────────────────────────────────────────

class Medicine {
  final String id;
  final String name;
  final String category;
  final double price;
  final String description;
  final String usage;
  final String sideEffects;
  final String image;
  final bool inStock;
  final double rating;
  final int reviewCount;

  const Medicine({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    required this.usage,
    required this.sideEffects,
    required this.image,
    required this.inStock,
    required this.rating,
    required this.reviewCount,
  });

  bool get isNetworkImage =>
      image.startsWith('http://') || image.startsWith('https://');

  bool get isAssetImage => image.startsWith('assets/');

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'price': price,
        'description': description,
        'usage': usage,
        'sideEffects': sideEffects,
        'image': image,
        'inStock': inStock,
        'rating': rating,
        'reviewCount': reviewCount,
      };

  factory Medicine.fromJson(Map<String, dynamic> j) => Medicine(
        id: j['id'],
        name: j['name'],
        category: j['category'],
        price: (j['price'] as num).toDouble(),
        description: j['description'],
        usage: j['usage'],
        sideEffects: j['sideEffects'],
        image: j['image'],
        inStock: j['inStock'],
        rating: (j['rating'] as num).toDouble(),
        reviewCount: j['reviewCount'],
      );
}

class CartItem {
  final Medicine medicine;
  int quantity;
  CartItem({required this.medicine, this.quantity = 1});
}

class Order {
  final String id;
  final List<CartItem> items;
  final double total;
  final DateTime date;
  String status;

  Order({
    required this.id,
    required this.items,
    required this.total,
    required this.date,
    this.status = 'Pending',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'items': items
            .map((i) =>
                {'medicine': i.medicine.toJson(), 'quantity': i.quantity})
            .toList(),
        'total': total,
        'date': date.toIso8601String(),
        'status': status,
      };

  factory Order.fromJson(Map<String, dynamic> j) {
    final itemsJson = j['items'] as List;
    return Order(
      id: j['id'],
      items: itemsJson
          .map((i) => CartItem(
                medicine: Medicine.fromJson(i['medicine']),
                quantity: i['quantity'],
              ))
          .toList(),
      total: (j['total'] as num).toDouble(),
      date: DateTime.parse(j['date']),
      status: j['status'],
    );
  }
}

// ─────────────────────────────────────────────
// APP STATE
// ─────────────────────────────────────────────

class AppState extends ChangeNotifier {
  List<CartItem> _cart = [];
  List<Order> _orders = [];
  List<String> _favoriteIds = [];
  List<String> _recentIds = [];
  bool _darkMode = false;

  List<CartItem> get cart => _cart;
  List<Order> get orders => _orders;
  List<String> get favoriteIds => _favoriteIds;
  List<String> get recentIds => _recentIds;
  bool get darkMode => _darkMode;

  double get cartTotal =>
      _cart.fold(0, (sum, i) => sum + i.medicine.price * i.quantity);
  int get cartCount => _cart.fold(0, (sum, i) => sum + i.quantity);

  AppState() {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _favoriteIds = prefs.getStringList('favorites') ?? [];
    _recentIds = prefs.getStringList('recents') ?? [];
    _darkMode = prefs.getBool('darkMode') ?? false;
    final ordersJson = prefs.getStringList('orders') ?? [];
    _orders = ordersJson
        .map((s) => Order.fromJson(jsonDecode(s)))
        .toList()
        .reversed
        .toList();
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorites', _favoriteIds);
    await prefs.setStringList('recents', _recentIds);
    await prefs.setBool('darkMode', _darkMode);
    await prefs.setStringList(
        'orders', _orders.map((o) => jsonEncode(o.toJson())).toList());
  }

  void toggleDarkMode() {
    _darkMode = !_darkMode;
    _save();
    notifyListeners();
  }

  void addToCart(Medicine m) {
    final idx = _cart.indexWhere((i) => i.medicine.id == m.id);
    if (idx >= 0) {
      _cart[idx].quantity++;
    } else {
      _cart.add(CartItem(medicine: m));
    }
    notifyListeners();
  }

  void removeFromCart(String id) {
    _cart.removeWhere((i) => i.medicine.id == id);
    notifyListeners();
  }

  void updateQuantity(String id, int delta) {
    final idx = _cart.indexWhere((i) => i.medicine.id == id);
    if (idx >= 0) {
      _cart[idx].quantity = (_cart[idx].quantity + delta).clamp(1, 99);
      notifyListeners();
    }
  }

  bool isFavorite(String id) => _favoriteIds.contains(id);

  void toggleFavorite(String id) {
    if (_favoriteIds.contains(id)) {
      _favoriteIds.remove(id);
    } else {
      _favoriteIds.add(id);
    }
    _save();
    notifyListeners();
  }

  void addRecent(String id) {
    _recentIds.remove(id);
    _recentIds.insert(0, id);
    if (_recentIds.length > 10) _recentIds = _recentIds.sublist(0, 10);
    _save();
    notifyListeners();
  }

  void placeOrder() {
    if (_cart.isEmpty) return;
    final order = Order(
      id: 'ORD-${DateTime.now().millisecondsSinceEpoch}',
      items: List.from(_cart),
      total: cartTotal,
      date: DateTime.now(),
    );
    _orders.insert(0, order);
    _cart.clear();
    _save();
    notifyListeners();
  }
}

// ─────────────────────────────────────────────
// DATA
// ─────────────────────────────────────────────

final List<Medicine> allMedicines = [
  Medicine(
    id: '1',
    name: 'Paracetamol 500mg',
    category: 'Tablets',
    price: 5.99,
    description:
        'A common pain reliever and fever reducer used for mild to moderate pain.',
    usage:
        'Take 1–2 tablets every 4–6 hours as needed. Do not exceed 8 tablets in 24 hours.',
    sideEffects: 'Rarely, may cause skin rash or liver damage with overdose.',
    image: 'assets/images/1.png',
    inStock: true,
    rating: 4.8,
    reviewCount: 1240,
  ),
  Medicine(
    id: '2',
    name: 'Amoxicillin 250mg',
    category: 'Tablets',
    price: 12.49,
    description:
        'Antibiotic used to treat various bacterial infections including ear, throat, and urinary tract infections.',
    usage: 'Take 1 capsule 3 times daily for 7–10 days or as prescribed.',
    sideEffects:
        'May cause nausea, diarrhea, or allergic reactions. Avoid if allergic to penicillin.',
    image: 'assets/images/2.png',
    inStock: true,
    rating: 4.5,
    reviewCount: 876,
  ),
  Medicine(
    id: '3',
    name: 'Ibuprofen 400mg',
    category: 'Tablets',
    price: 7.25,
    description:
        'Non-steroidal anti-inflammatory drug (NSAID) for pain, inflammation, and fever.',
    usage:
        'Take 1 tablet 3 times daily with food. Do not use for more than 10 days.',
    sideEffects:
        'May cause stomach upset, heartburn, or increased blood pressure.',
    image: 'assets/images/3.png',
    inStock: true,
    rating: 4.6,
    reviewCount: 980,
  ),
  Medicine(
    id: '4',
    name: 'Vitamin C 1000mg',
    category: 'Vitamins',
    price: 9.99,
    description:
        'Essential vitamin for immune system support, skin health, and antioxidant protection.',
    usage: 'Take 1 tablet daily with water, preferably with a meal.',
    sideEffects:
        'High doses may cause stomach upset or kidney stones in rare cases.',
    image: 'assets/images/4.png',
    inStock: true,
    rating: 4.9,
    reviewCount: 2100,
  ),
  Medicine(
    id: '5',
    name: 'Cough Syrup 100ml',
    category: 'Syrups',
    price: 8.75,
    description:
        'Relieves dry cough and soothes irritated throat. Contains dextromethorphan.',
    usage: 'Take 10ml every 6–8 hours. Do not exceed 4 doses per day.',
    sideEffects: 'May cause drowsiness or dizziness. Do not drive after use.',
    image: 'assets/images/5.png',
    inStock: true,
    rating: 4.3,
    reviewCount: 543,
  ),
  Medicine(
    id: '6',
    name: 'Insulin Injection',
    category: 'Injections',
    price: 45.00,
    description:
        'Human insulin used for management of diabetes mellitus type 1 and type 2.',
    usage:
        'Administer subcutaneously as directed by your physician. Dose varies by patient.',
    sideEffects: 'Hypoglycemia, injection site reactions, weight gain.',
    image: 'assets/images/6.png',
    inStock: true,
    rating: 4.7,
    reviewCount: 420,
  ),
  Medicine(
    id: '7',
    name: 'Omega-3 Fish Oil',
    category: 'Supplements',
    price: 15.50,
    description:
        'Supports heart health, brain function, and reduces inflammation with EPA & DHA.',
    usage: 'Take 2 softgels daily with meals.',
    sideEffects: 'May cause fishy aftertaste or mild digestive discomfort.',
    image: 'assets/images/7.png',
    inStock: true,
    rating: 4.4,
    reviewCount: 1340,
  ),
  Medicine(
    id: '8',
    name: 'Multivitamin Daily',
    category: 'Vitamins',
    price: 18.99,
    description:
        'Complete daily multivitamin with 23 essential vitamins and minerals for overall wellness.',
    usage: 'Take 1 tablet daily with breakfast.',
    sideEffects:
        'Generally well tolerated. May cause mild nausea if taken on empty stomach.',
    image: 'assets/images/8.png',
    inStock: true,
    rating: 4.7,
    reviewCount: 3200,
  ),
  Medicine(
    id: '9',
    name: 'Antacid Syrup 200ml',
    category: 'Syrups',
    price: 6.50,
    description:
        'Provides fast relief from acidity, heartburn, and indigestion.',
    usage: 'Take 10–20ml after meals or at bedtime.',
    sideEffects: 'May cause constipation or diarrhea. Not for long-term use.',
    image: 'assets/images/9.png',
    inStock: false,
    rating: 4.1,
    reviewCount: 380,
  ),
  Medicine(
    id: '10',
    name: 'Zinc Supplement 50mg',
    category: 'Supplements',
    price: 11.25,
    description: 'Supports immune function, wound healing, and DNA synthesis.',
    usage: 'Take 1 tablet daily with food.',
    sideEffects:
        'High doses may cause nausea. Take with food to reduce stomach upset.',
    image: 'assets/images/10.png',
    inStock: true,
    rating: 4.5,
    reviewCount: 670,
  ),
  Medicine(
    id: '11',
    name: 'Cetirizine 10mg',
    category: 'Tablets',
    price: 4.75,
    description:
        'Antihistamine for relief of allergy symptoms including runny nose, sneezing, and hives.',
    usage: 'Take 1 tablet once daily. Can be taken with or without food.',
    sideEffects: 'May cause drowsiness, dry mouth, or headache.',
    image: 'assets/images/11.png',
    inStock: true,
    rating: 4.6,
    reviewCount: 891,
  ),
  Medicine(
    id: '12',
    name: 'Vitamin D3 1000 IU',
    category: 'Vitamins',
    price: 13.99,
    description:
        'Essential for bone health, immune function, and calcium absorption.',
    usage:
        'Take 1 capsule daily with a meal containing fat for best absorption.',
    sideEffects: 'Overdose may cause hypercalcemia. Follow recommended dose.',
    image: 'assets/images/12.png',
    inStock: true,
    rating: 4.8,
    reviewCount: 1560,
  ),
];

const List<Map<String, dynamic>> categories = [
  {'name': 'Tablets', 'image': '💊', 'color': Color(0xFF4CAF50)},
  {'name': 'Syrups', 'image': '🍶', 'color': Color(0xFF2196F3)},
  {'name': 'Injections', 'image': '💉', 'color': Color(0xFFFF5722)},
  {'name': 'Vitamins', 'image': '🌿', 'color': Color(0xFFFF9800)},
  {'name': 'Supplements', 'image': '⚗️', 'color': Color(0xFF9C27B0)},
];

const List<Map<String, String>> banners = [
  {'title': '20% Off\nVitamins', 'sub': 'Limited time offer', 'image': '🌿'},
  {'title': 'Free Delivery\nOver \$30', 'sub': 'Today only', 'image': '🚚'},
  {'title': 'New Stock\nAntibiotics', 'sub': 'Just arrived', 'image': '💊'},
];

// ─────────────────────────────────────────────
// THEME
// ─────────────────────────────────────────────

class MedifyTheme {
  static const Color primary = Color(0xFF00A86B);
  static const Color primaryDark = Color(0xFF007A4D);
  static const Color primaryLight = Color(0xFFE8F5E9);
  static const Color surface = Color(0xFFF8FFF8);

  static ThemeData light() => ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: primary, brightness: Brightness.light),
        scaffoldBackgroundColor: surface,
        cardColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF1A2E1A),
          elevation: 0,
          centerTitle: false,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            padding:
                const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
          ),
        ),
        useMaterial3: true,
      );

  static ThemeData dark() => ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: primary, brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF0D1F0D),
        cardColor: const Color(0xFF1A2E1A),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0D1F0D),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            padding:
                const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
          ),
        ),
        useMaterial3: true,
      );
}

// ─────────────────────────────────────────────
// MAIN APP
// ─────────────────────────────────────────────

class MedifyApp extends StatefulWidget {
  const MedifyApp({super.key});

  @override
  State<MedifyApp> createState() => _MedifyAppState();
}

class _MedifyAppState extends State<MedifyApp> {
  final AppState _appState = AppState();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _appState,
      builder: (context, _) {
        return MaterialApp(
          title: 'Medify',
          debugShowCheckedModeBanner: false,
          theme: MedifyTheme.light(),
          darkTheme: MedifyTheme.dark(),
          themeMode: _appState.darkMode ? ThemeMode.dark : ThemeMode.light,
          home: SplashScreen(appState: _appState),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// SPLASH SCREEN
// ─────────────────────────────────────────────

class SplashScreen extends StatefulWidget {
  final AppState appState;
  const SplashScreen({super.key, required this.appState});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fade;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1500));
    _fade = Tween<double>(begin: 0, end: 1).animate(CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0, 0.6, curve: Curves.easeIn)));
    _scale = Tween<double>(begin: 0.7, end: 1).animate(CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0, 0.6, curve: Curves.elasticOut)));
    _ctrl.forward();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(PageRouteBuilder(
          pageBuilder: (_, a, __) => MainShell(appState: widget.appState),
          transitionsBuilder: (_, a, __, child) =>
              FadeTransition(opacity: a, child: child),
          transitionDuration: const Duration(milliseconds: 600),
        ));
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF00A86B), Color(0xFF007A4D), Color(0xFF004D2E)],
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 30,
                            offset: const Offset(0, 10))
                      ],
                    ),
                    child: Center(
                        child: Image.asset('assets/images/logo.png',
                            width: 80, height: 80)),
                  ),
                  const SizedBox(height: 24),
                  const Text('Medify',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2)),
                  const SizedBox(height: 8),
                  Text('Your Health. Our Priority.',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 15,
                          letterSpacing: 1.2)),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// NAV ITEM DATA
// ─────────────────────────────────────────────

class _NavItemData {
  final IconData activeIcon;
  final IconData inactiveIcon;
  final String label;
  const _NavItemData(this.activeIcon, this.inactiveIcon, this.label);
}

const _navItems = [
  _NavItemData(Icons.home_rounded, Icons.home_outlined, 'Home'),
  _NavItemData(
      Icons.shopping_cart_rounded, Icons.shopping_cart_outlined, 'Cart'),
  _NavItemData(
      Icons.receipt_long_rounded, Icons.receipt_long_outlined, 'Orders'),
  _NavItemData(
      Icons.favorite_rounded, Icons.favorite_outline_rounded, 'Saved'),
];

// ─────────────────────────────────────────────
// MAIN SHELL
// ─────────────────────────────────────────────

class MainShell extends StatefulWidget {
  final AppState appState;
  const MainShell({super.key, required this.appState});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with TickerProviderStateMixin {
  int _currentIndex = 0;
  int _previousIndex = 0;

  late final List<AnimationController> _iconCtrl;
  late final AnimationController _pageCtrl;
  late final Animation<double> _pageFade;
  late final Animation<Offset> _slideIn;
  late final Animation<Offset> _slideOut;

  @override
  void initState() {
    super.initState();
    _iconCtrl = List.generate(
      _navItems.length,
      (_) => AnimationController(
          vsync: this, duration: const Duration(milliseconds: 350)),
    );
    _iconCtrl[0].value = 1.0;

    _pageCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300));
    _pageFade = CurvedAnimation(parent: _pageCtrl, curve: Curves.easeOut);
    _slideIn = Tween<Offset>(begin: const Offset(0.05, 0), end: Offset.zero)
        .animate(CurvedAnimation(parent: _pageCtrl, curve: Curves.easeOut));
    _slideOut = Tween<Offset>(begin: Offset.zero, end: const Offset(-0.05, 0))
        .animate(CurvedAnimation(parent: _pageCtrl, curve: Curves.easeIn));

    _pageCtrl.value = 1.0;
  }

  @override
  void dispose() {
    for (final c in _iconCtrl) {
      c.dispose();
    }
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _switchTab(int newIndex) async {
    if (newIndex == _currentIndex) return;
    _iconCtrl[_currentIndex].reverse();
    _pageCtrl.reset();
    setState(() {
      _previousIndex = _currentIndex;
      _currentIndex = newIndex;
    });
    _iconCtrl[newIndex].forward();
    _pageCtrl.forward();
  }

  List<Widget> get _pages => [
        HomeScreen(appState: widget.appState),
        CartScreen(appState: widget.appState),
        OrdersScreen(appState: widget.appState),
        FavoritesScreen(appState: widget.appState),
      ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final isDark = widget.appState.darkMode;
        return Scaffold(
          body: AnimatedBuilder(
            animation: _pageCtrl,
            builder: (_, __) {
              final t = _pageCtrl.value;
              return Stack(
                children: [
                  if (t < 1.0)
                    Opacity(
                      opacity: (1.0 - t).clamp(0.0, 1.0),
                      child: SlideTransition(
                          position: _slideOut,
                          child: _pages[_previousIndex]),
                    ),
                  FadeTransition(
                    opacity: _pageFade,
                    child: SlideTransition(
                        position: _slideIn, child: _pages[_currentIndex]),
                  ),
                ],
              );
            },
          ),
          bottomNavigationBar: _MedifyBottomNav(
            currentIndex: _currentIndex,
            cartCount: widget.appState.cartCount,
            iconCtrl: _iconCtrl,
            isDark: isDark,
            onTap: _switchTab,
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// ANIMATED BOTTOM NAV BAR
// ─────────────────────────────────────────────

class _MedifyBottomNav extends StatelessWidget {
  final int currentIndex;
  final int cartCount;
  final List<AnimationController> iconCtrl;
  final bool isDark;
  final ValueChanged<int> onTap;

  const _MedifyBottomNav({
    required this.currentIndex,
    required this.cartCount,
    required this.iconCtrl,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF0D1F0D) : Colors.white;
    final width = MediaQuery.of(context).size.width;
    final itemW = width / _navItems.length;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
              color: MedifyTheme.primary.withOpacity(0.10),
              blurRadius: 28,
              offset: const Offset(0, -6)),
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeInOutCubic,
                left: currentIndex * itemW + (itemW - 68) / 2,
                top: 8,
                child: Container(
                  width: 68,
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [MedifyTheme.primary, MedifyTheme.primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(19),
                    boxShadow: [
                      BoxShadow(
                          color: MedifyTheme.primary.withOpacity(0.45),
                          blurRadius: 14,
                          spreadRadius: 0,
                          offset: const Offset(0, 5)),
                    ],
                  ),
                ),
              ),
              Row(
                children: List.generate(_navItems.length, (i) {
                  final item = _navItems[i];
                  final isActive = currentIndex == i;
                  final badge = (i == 1 && cartCount > 0) ? cartCount : 0;

                  return Expanded(
                    child: GestureDetector(
                      onTap: () => onTap(i),
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        height: 70,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedBuilder(
                              animation: iconCtrl[i],
                              builder: (_, __) {
                                final t = Curves.elasticOut
                                    .transform(iconCtrl[i].value);
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Transform.scale(
                                      scale: isActive ? 0.85 + t * 0.2 : 1.0,
                                      child: Transform.translate(
                                        offset: Offset(
                                            0,
                                            isActive
                                                ? -3.0 * iconCtrl[i].value
                                                : 0),
                                        child: Icon(
                                          isActive
                                              ? item.activeIcon
                                              : item.inactiveIcon,
                                          size: 23,
                                          color: isActive
                                              ? Colors.white
                                              : (isDark
                                                  ? const Color.fromARGB(
                                                      181, 255, 255, 255)
                                                  : const Color.fromARGB(
                                                      255, 134, 133, 133)),
                                        ),
                                      ),
                                    ),
                                    if (badge > 0)
                                      Positioned(
                                        right: -9,
                                        top: -7,
                                        child: Container(
                                          constraints: const BoxConstraints(
                                              minWidth: 18, minHeight: 18),
                                          padding: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(
                                              color: Colors.redAccent,
                                              shape: BoxShape.circle),
                                          child: Text(
                                            badge > 9 ? '9+' : '$badge',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 5),
                            AnimatedBuilder(
                              animation: iconCtrl[i],
                              builder: (_, __) {
                                final t = iconCtrl[i].value;
                                return Transform.translate(
                                  offset: Offset(0, (1 - t) * 6),
                                  child: Opacity(
                                    opacity: isActive
                                        ? t.clamp(0.0, 1.0)
                                        : ((1 - t) * 0.55).clamp(0.0, 1.0),
                                    child: Text(
                                      item.label,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: isActive
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                        color: isActive
                                            ? MedifyTheme.primary
                                            : (isDark
                                                ? const Color.fromARGB(
                                                    181, 255, 255, 255)
                                                : const Color.fromARGB(
                                                    255, 49, 49, 49)),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// MEDICINE IMAGE HELPER  ← THE KEY FIX
// Handles: network URLs, asset paths, emoji fallback
// ─────────────────────────────────────────────

class _MedImg extends StatelessWidget {
  final Medicine m;
  final double w;
  final double h;
  final double radius;
  final double emojiSize;

  const _MedImg({
    required this.m,
    this.w = 80,
    this.h = 80,
    this.radius = 0,
    this.emojiSize = 40,
  });

  Widget _fallback() => SizedBox(
      width: w,
      height: h,
      child:
          Center(child: Text('💊', style: TextStyle(fontSize: emojiSize * 0.65))));

  @override
  Widget build(BuildContext context) {
    // ── Network image ──
    if (m.isNetworkImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.network(
          m.image,
          width: w,
          height: h,
          fit: BoxFit.cover,
          loadingBuilder: (_, child, prog) {
            if (prog == null) return child;
            return SizedBox(
              width: w,
              height: h,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: MedifyTheme.primary,
                    value: prog.expectedTotalBytes != null
                        ? prog.cumulativeBytesLoaded /
                            prog.expectedTotalBytes!
                        : null,
                  ),
                ),
              ),
            );
          },
          errorBuilder: (_, __, ___) => _fallback(),
        ),
      );
    }

    // ── Local asset image ──
    if (m.isAssetImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          m.image,
          width: w,
          height: h,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback(),
        ),
      );
    }

    // ── Emoji fallback ──
    return SizedBox(
      width: w,
      height: h,
      child: Center(child: Text(m.image, style: TextStyle(fontSize: emojiSize))),
    );
  }
}

// ─────────────────────────────────────────────
// HOME SCREEN
// ─────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  final AppState appState;
  const HomeScreen({super.key, required this.appState});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _bannerIndex = 0;
  final PageController _pageCtrl = PageController();

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), _autoBanner);
  }

  void _autoBanner() {
    if (!mounted) return;
    final next = (_bannerIndex + 1) % banners.length;
    _pageCtrl.animateToPage(next,
        duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
    setState(() => _bannerIndex = next);
    Future.delayed(const Duration(seconds: 3), _autoBanner);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.appState.darkMode;
    final recentMeds = widget.appState.recentIds
        .map((id) => allMedicines.firstWhere((m) => m.id == id,
            orElse: () => allMedicines.first))
        .toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [MedifyTheme.primary, MedifyTheme.primaryDark]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                  child: Image.asset('assets/images/logo.png',
                      width: 30, height: 30)),
            ),
            const SizedBox(width: 10),
            const Text('Medify',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: MedifyTheme.primary)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            onPressed: widget.appState.toggleDarkMode,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          const SizedBox(height: 12),

          // ── Search bar ──
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (_, a, __) =>
                    SearchScreen(appState: widget.appState),
                transitionsBuilder: (_, a, __, child) => SlideTransition(
                  position: Tween<Offset>(
                          begin: const Offset(1, 0), end: Offset.zero)
                      .animate(
                          CurvedAnimation(parent: a, curve: Curves.easeOut)),
                  child: child,
                ),
              ),
            ),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF1A2E1A) : MedifyTheme.primaryLight,
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: MedifyTheme.primary.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.search,
                      color: MedifyTheme.primary.withOpacity(0.7)),
                  const SizedBox(width: 10),
                  Text('Search medicines...',
                      style:
                          TextStyle(color: Colors.grey.shade500, fontSize: 14)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // ── Banner Slider ──
          SizedBox(
            height: 140,
            child: PageView.builder(
              controller: _pageCtrl,
              onPageChanged: (i) => setState(() => _bannerIndex = i),
              itemCount: banners.length,
              itemBuilder: (_, i) {
                final b = banners[i];
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [MedifyTheme.primary, MedifyTheme.primaryDark]),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(b['title']!,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2)),
                            const SizedBox(height: 6),
                            Text(b['sub']!,
                                style: TextStyle(
                                    color: Colors.white.withOpacity(0.8),
                                    fontSize: 13)),
                          ],
                        ),
                      ),
                      Text(b['image']!, style: const TextStyle(fontSize: 50)),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              banners.length,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: _bannerIndex == i ? 20 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _bannerIndex == i
                      ? MedifyTheme.primary
                      : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // ── Categories ──
          _sectionHeader('Categories', null),
          const SizedBox(height: 12),
          SizedBox(
            height: 90,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final cat = categories[i];
                return GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    PageRouteBuilder(
                      pageBuilder: (_, a, __) => SearchScreen(
                          appState: widget.appState,
                          initialCategory: cat['name']),
                      transitionsBuilder: (_, a, __, child) =>
                          FadeTransition(opacity: a, child: child),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: (cat['color'] as Color).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color:
                                  (cat['color'] as Color).withOpacity(0.3)),
                        ),
                        child: Center(
                            child: Text(cat['image']!,
                                style: const TextStyle(fontSize: 26))),
                      ),
                      const SizedBox(height: 6),
                      Text(cat['name']!,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : Colors.black87)),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // ── Popular Medicines ──
          _sectionHeader('Popular Medicines', () {
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (_, a, __) =>
                    SearchScreen(appState: widget.appState),
                transitionsBuilder: (_, a, __, child) =>
                    FadeTransition(opacity: a, child: child),
              ),
            );
          }),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.77,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: allMedicines.length > 6 ? 6 : allMedicines.length,
            itemBuilder: (_, i) =>
                MedicineCard(medicine: allMedicines[i], appState: widget.appState),
          ),

          // ── Recently Viewed ──
          if (recentMeds.isNotEmpty) ...[
            const SizedBox(height: 24),
            _sectionHeader('Recently Viewed', null),
            const SizedBox(height: 12),
            SizedBox(
              height: 142,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recentMeds.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) => _recentCard(recentMeds[i], isDark),
              ),
            ),
          ],
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, VoidCallback? onSeeAll) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style:
                const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        if (onSeeAll != null)
          GestureDetector(
            onTap: onSeeAll,
            child: const Text('See All',
                style: TextStyle(
                    color: MedifyTheme.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }

  Widget _recentCard(Medicine m, bool isDark) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, a, __) =>
              ProductDetailScreen(medicine: m, appState: widget.appState),
          transitionsBuilder: (_, a, __, child) =>
              FadeTransition(opacity: a, child: child),
        ),
      ),
      child: Container(
        width: 115,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1A2E1A) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 10,
                offset: const Offset(0, 2))
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _MedImg(m: m, w: 52, h: 52, radius: 8, emojiSize: 28),
            const SizedBox(height: 6),
            Text(m.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('\$${m.price.toStringAsFixed(2)}',
                style: const TextStyle(
                    fontSize: 12,
                    color: MedifyTheme.primary,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// MEDICINE CARD  ← FIXED: uses _MedImg everywhere
// ─────────────────────────────────────────────

class MedicineCard extends StatefulWidget {
  final Medicine medicine;
  final AppState appState;
  const MedicineCard(
      {super.key, required this.medicine, required this.appState});

  @override
  State<MedicineCard> createState() => _MedicineCardState();
}

class _MedicineCardState extends State<MedicineCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.medicine;
    final isDark = widget.appState.darkMode;

    return ListenableBuilder(
      listenable: widget.appState,
      builder: (_, __) {
        final isFav = widget.appState.isFavorite(m.id);
        return GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () {
            widget.appState.addRecent(m.id);
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (_, a, __) =>
                    ProductDetailScreen(medicine: m, appState: widget.appState),
                transitionsBuilder: (_, a, __, child) =>
                    FadeTransition(opacity: a, child: child),
              ),
            );
          },
          child: AnimatedScale(
            scale: _pressed ? 0.95 : 1.0,
            duration: const Duration(milliseconds: 100),
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A2E1A) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.07),
                      blurRadius: 12,
                      offset: const Offset(0, 4))
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Image area — now always uses _MedImg ──
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(18)),
                        child: Container(
                          height: 95,
                          width: double.infinity,
                          color: MedifyTheme.primaryLight
                              .withOpacity(isDark ? 0.08 : 1),
                          child: _MedImg(
                            m: m,
                            w: double.infinity,
                            h: 95,
                            radius: 0,
                            emojiSize: 44,
                          ),
                        ),
                      ),
                      // Favourite icon
                      Positioned(
                        right: 8,
                        top: 8,
                        child: GestureDetector(
                          onTap: () => widget.appState.toggleFavorite(m.id),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.92),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                    color: Colors.black.withOpacity(0.12),
                                    blurRadius: 6)
                              ],
                            ),
                            child: Icon(
                              isFav ? Icons.favorite : Icons.favorite_border,
                              size: 15,
                              color: isFav ? Colors.red : Colors.grey,
                            ),
                          ),
                        ),
                      ),
                      // Out of stock overlay
                      if (!m.inStock)
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(18)),
                            child: Container(
                              color: Colors.black.withOpacity(0.45),
                              child: const Center(
                                child: Text('Out of Stock',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  // ── Info ──
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(m.category,
                            style: TextStyle(
                                fontSize: 10, color: Colors.grey.shade500)),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('\$${m.price.toStringAsFixed(2)}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: MedifyTheme.primary,
                                    fontWeight: FontWeight.w800)),
                            GestureDetector(
                              onTap: m.inStock
                                  ? () {
                                      widget.appState.addToCart(m);
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                        content:
                                            Text('${m.name} added to cart'),
                                        backgroundColor: MedifyTheme.primary,
                                        duration: const Duration(seconds: 1),
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                      ));
                                    }
                                  : null,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: m.inStock
                                      ? MedifyTheme.primary
                                      : Colors.grey,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.add,
                                    color: Colors.white, size: 18),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// SEARCH SCREEN
// ─────────────────────────────────────────────

class SearchScreen extends StatefulWidget {
  final AppState appState;
  final String? initialCategory;
  const SearchScreen(
      {super.key, required this.appState, this.initialCategory});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';
  String? _category;
  double _minPrice = 0;
  double _maxPrice = 100;
  bool? _inStock;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
  }

  List<Medicine> get filtered => allMedicines.where((m) {
        final q = _query.toLowerCase();
        final mQ = q.isEmpty ||
            m.name.toLowerCase().contains(q) ||
            m.category.toLowerCase().contains(q);
        final mC = _category == null || m.category == _category;
        final mP = m.price >= _minPrice && m.price <= _maxPrice;
        final mS = _inStock == null || m.inStock == _inStock;
        return mQ && mC && mP && mS;
      }).toList();

  @override
  Widget build(BuildContext context) {
    final isDark = widget.appState.darkMode;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Medicines',
            style: TextStyle(fontWeight: FontWeight.w800)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _ctrl,
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search medicines...',
                prefixIcon:
                    const Icon(Icons.search, color: MedifyTheme.primary),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _ctrl.clear();
                          setState(() => _query = '');
                        })
                    : null,
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF1A2E1A)
                    : MedifyTheme.primaryLight,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _chip('All', _category == null,
                    () => setState(() => _category = null)),
                const SizedBox(width: 8),
                ...categories.map((c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _chip(c['name']!, _category == c['name'],
                          () => setState(() => _category = c['name'])),
                    )),
                const SizedBox(width: 4),
                FilterChip(
                  label: const Text('In Stock'),
                  selected: _inStock == true,
                  onSelected: (v) =>
                      setState(() => _inStock = v ? true : null),
                  selectedColor: MedifyTheme.primary.withOpacity(0.15),
                  checkmarkColor: MedifyTheme.primary,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text('\$${_minPrice.toInt()} – \$${_maxPrice.toInt()}',
                    style: const TextStyle(
                        fontSize: 12,
                        color: MedifyTheme.primary,
                        fontWeight: FontWeight.w600)),
                Expanded(
                  child: RangeSlider(
                    values: RangeValues(_minPrice, _maxPrice),
                    min: 0,
                    max: 100,
                    activeColor: MedifyTheme.primary,
                    onChanged: (v) => setState(() {
                      _minPrice = v.start;
                      _maxPrice = v.end;
                    }),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('${filtered.length} results',
                  style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.w600)),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                        Text('🔍', style: TextStyle(fontSize: 50)),
                        SizedBox(height: 12),
                        Text('No medicines found',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600)),
                      ]))
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.77,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => MedicineCard(
                        medicine: filtered[i], appState: widget.appState),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? MedifyTheme.primary
              : MedifyTheme.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                color: selected ? Colors.white : MedifyTheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// PRODUCT DETAIL SCREEN  ← FIXED: uses _MedImg for hero
// ─────────────────────────────────────────────

class ProductDetailScreen extends StatefulWidget {
  final Medicine medicine;
  final AppState appState;
  const ProductDetailScreen(
      {super.key, required this.medicine, required this.appState});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<Offset> _slide;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _slide = Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _fade = Tween<double>(begin: 0, end: 1)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeIn));
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.medicine;
    final isDark = widget.appState.darkMode;

    return ListenableBuilder(
      listenable: widget.appState,
      builder: (_, __) {
        final isFav = widget.appState.isFavorite(m.id);
        return Scaffold(
          appBar: AppBar(
            title: Text(m.category,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            actions: [
              IconButton(
                icon: Icon(isFav ? Icons.favorite : Icons.favorite_border,
                    color: isFav ? Colors.red : null),
                onPressed: () => widget.appState.toggleFavorite(m.id),
              ),
            ],
          ),
          body: FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Hero image — now always uses _MedImg ──
                    Stack(
                      children: [
                        Container(
                          width: double.infinity,
                          height: 240,
                          color: isDark
                              ? const Color(0xFF1A2E1A)
                              : MedifyTheme.primaryLight,
                          child: _MedImg(
                            m: m,
                            w: double.infinity,
                            h: 240,
                            radius: 0,
                            emojiSize: 80,
                          ),
                        ),
                        // Bottom gradient overlay
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            height: 80,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  (isDark
                                          ? const Color(0xFF0D1F0D)
                                          : MedifyTheme.surface)
                                      .withOpacity(0.95),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.star,
                                  color: Colors.amber, size: 16),
                              const SizedBox(width: 4),
                              Text('${m.rating}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              Text(' (${m.reviewCount} reviews)',
                                  style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(m.name,
                                    style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: m.inStock
                                      ? MedifyTheme.primary.withOpacity(0.12)
                                      : Colors.red.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  m.inStock ? 'In Stock' : 'Out of Stock',
                                  style: TextStyle(
                                    color: m.inStock
                                        ? MedifyTheme.primary
                                        : Colors.red,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(m.category,
                              style:
                                  TextStyle(color: Colors.grey.shade500)),
                          const SizedBox(height: 10),
                          Text('\$${m.price.toStringAsFixed(2)}',
                              style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: MedifyTheme.primary)),
                          const SizedBox(height: 20),
                          _infoCard('📋 Description', m.description, isDark),
                          const SizedBox(height: 12),
                          _infoCard(
                              '💡 Usage Instructions', m.usage, isDark),
                          const SizedBox(height: 12),
                          _sideEffectsCard(m.sideEffects, isDark),
                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          bottomNavigationBar: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A2E1A) : Colors.white,
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.07),
                    blurRadius: 16,
                    offset: const Offset(0, -4))
              ],
            ),
            child: SafeArea(
              child: ElevatedButton.icon(
                onPressed: m.inStock
                    ? () {
                        widget.appState.addToCart(m);
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('${m.name} added to cart! 🛒'),
                          backgroundColor: MedifyTheme.primary,
                          duration: const Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ));
                      }
                    : null,
                icon: const Icon(Icons.shopping_cart_outlined),
                label: Text(m.inStock ? 'Add to Cart' : 'Out of Stock',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _infoCard(String title, String content, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color:
            isDark ? const Color(0xFF1A2E1A) : MedifyTheme.primaryLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 8),
          Text(content,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: isDark ? Colors.white70 : Colors.black87)),
        ],
      ),
    );
  }

  Widget _sideEffectsCard(String content, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text('⚠️', style: TextStyle(fontSize: 16)),
              SizedBox(width: 6),
              Text('Side Effects',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Colors.orange)),
            ],
          ),
          const SizedBox(height: 8),
          Text(content,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: isDark ? Colors.white70 : Colors.black87)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// CART SCREEN
// ─────────────────────────────────────────────

class CartScreen extends StatelessWidget {
  final AppState appState;
  const CartScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final cart = appState.cart;
        final isDark = appState.darkMode;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const Text('My Cart',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: cart.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('🛒', style: TextStyle(fontSize: 60)),
                      SizedBox(height: 16),
                      Text('Your cart is empty',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                      SizedBox(height: 8),
                      Text('Add medicines to get started',
                          style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: cart.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 12),
                        itemBuilder: (_, i) =>
                            _cartTile(context, cart[i], isDark),
                      ),
                    ),
                    _orderSummary(context, isDark),
                  ],
                ),
        );
      },
    );
  }

  Widget _cartTile(BuildContext ctx, CartItem item, bool isDark) {
    final m = item.medicine;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2E1A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 60,
              height: 60,
              color: MedifyTheme.primaryLight.withOpacity(isDark ? 0.1 : 1),
              child: _MedImg(m: m, w: 60, h: 60, radius: 12, emojiSize: 28),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 2),
                Text('\$${m.price.toStringAsFixed(2)}',
                    style: const TextStyle(
                        color: MedifyTheme.primary,
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GestureDetector(
                onTap: () => appState.removeFromCart(m.id),
                child: const Icon(Icons.delete_outline,
                    size: 18, color: Colors.red),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _qBtn(Icons.remove, () => appState.updateQuantity(m.id, -1)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text('${item.quantity}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                  _qBtn(Icons.add, () => appState.updateQuantity(m.id, 1)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _qBtn(IconData icon, VoidCallback fn) => GestureDetector(
        onTap: fn,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              color: MedifyTheme.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 14, color: MedifyTheme.primary),
        ),
      );

  Widget _orderSummary(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2E1A) : Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, -4))
        ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            _row('Subtotal', '\$${appState.cartTotal.toStringAsFixed(2)}'),
            const SizedBox(height: 4),
            _row('Delivery', 'FREE', valueColor: MedifyTheme.primary),
            const Divider(height: 20),
            _row('Total', '\$${appState.cartTotal.toStringAsFixed(2)}',
                bold: true, valueColor: MedifyTheme.primary, fontSize: 17),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () {
                appState.placeOrder();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('✅ Order placed successfully!'),
                    backgroundColor: MedifyTheme.primary,
                    duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                );
              },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Place Order',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String l, String v,
      {bool bold = false, Color? valueColor, double fontSize = 14}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(l,
            style: TextStyle(
                fontSize: fontSize,
                color: bold ? null : Colors.grey,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w400)),
        Text(v,
            style: TextStyle(
                fontSize: fontSize,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
                color: valueColor)),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// ORDERS SCREEN
// ─────────────────────────────────────────────

class OrdersScreen extends StatelessWidget {
  final AppState appState;
  const OrdersScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final orders = appState.orders;
        final isDark = appState.darkMode;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const Text('My Orders',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: orders.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('📦', style: TextStyle(fontSize: 60)),
                      SizedBox(height: 16),
                      Text('No orders yet',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                      SizedBox(height: 8),
                      Text('Place your first order!',
                          style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: orders.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _orderCard(orders[i], isDark),
                ),
        );
      },
    );
  }

  Widget _orderCard(Order o, bool isDark) {
    final isPending = o.status == 'Pending';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2E1A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(o.id,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13)),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isPending
                      ? Colors.orange.withOpacity(0.12)
                      : Colors.green.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(o.status,
                    style: TextStyle(
                        color: isPending ? Colors.orange : Colors.green,
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
              '${o.date.day}/${o.date.month}/${o.date.year} — ${o.items.length} item(s)',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
          const SizedBox(height: 10),
          ...o.items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: _MedImg(
                          m: item.medicine,
                          w: 24,
                          h: 24,
                          radius: 5,
                          emojiSize: 16),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(item.medicine.name,
                          style: const TextStyle(fontSize: 13)),
                    ),
                    Text('x${item.quantity}',
                        style: const TextStyle(
                            color: Colors.grey, fontSize: 12)),
                  ],
                ),
              )),
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              Text('\$${o.total.toStringAsFixed(2)}',
                  style: const TextStyle(
                      color: MedifyTheme.primary,
                      fontWeight: FontWeight.w900,
                      fontSize: 15)),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// FAVORITES SCREEN
// ─────────────────────────────────────────────

class FavoritesScreen extends StatelessWidget {
  final AppState appState;
  const FavoritesScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final favMeds =
            allMedicines.where((m) => appState.isFavorite(m.id)).toList();
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const Text('Saved Medicines',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: favMeds.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('❤️', style: TextStyle(fontSize: 60)),
                      SizedBox(height: 16),
                      Text('No saved medicines',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                      SizedBox(height: 8),
                      Text('Tap the heart icon to save medicines',
                          style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.77,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: favMeds.length,
                  itemBuilder: (_, i) =>
                      MedicineCard(medicine: favMeds[i], appState: appState),
                ),
        );
      },
    );
  }
}