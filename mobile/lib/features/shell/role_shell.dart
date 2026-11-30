import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import 'customer_tabs.dart';
import 'mandor_tabs.dart';
import 'owner_tabs.dart';
import 'profile_tab.dart';

class RoleShell extends StatefulWidget {
  const RoleShell({super.key, required this.role, required this.email});
  final String role;
  final String email;

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  int _index = 0;
  bool _loading = true;

  Map _dashboard = {};
  List _barang = [];
  List _orders = [];
  List _schedules = [];
  List _invoices = [];
  final Map<int, int> _cart = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiClient.instance.get('/dashboard'),
      ApiClient.instance.get('/barang'),
      ApiClient.instance.get('/orders'),
      ApiClient.instance.get('/schedules'),
      ApiClient.instance.get('/invoices'),
    ]);

    if (!mounted) return;
    setState(() {
      if (results[0].ok && results[0].data['data'] is Map) {
        _dashboard = Map.from(results[0].data['data']);
      }
      if (results[1].ok && results[1].data['data'] is List) {
        _barang = List.from(results[1].data['data']);
      }
      if (results[2].ok && results[2].data['data'] is List) {
        _orders = List.from(results[2].data['data']);
      }
      if (results[3].ok && results[3].data['data'] is List) {
        _schedules = List.from(results[3].data['data']);
      }
      if (results[4].ok && results[4].data['data'] is List) {
        _invoices = List.from(results[4].data['data']);
      }
      _loading = false;
    });
  }

  String get _roleName =>
      {
        'pemilik': 'Pemilik',
        'mandor': 'Mandor',
        'pelanggan': 'Pelanggan',
      }[widget.role] ??
      'Pengguna';

  List<_NavItem> get _navItems {
    if (widget.role == 'pemilik') {
      return const [
        _NavItem('Ringkasan', Icons.space_dashboard_outlined),
        _NavItem('Stok', Icons.inventory_2_outlined),
        _NavItem('Pembayaran', Icons.account_balance_wallet_outlined),
        _NavItem('Profil', Icons.person_outline),
      ];
    }
    if (widget.role == 'mandor') {
      return const [
        _NavItem('Tugas', Icons.assignment_outlined),
        _NavItem('Riwayat', Icons.history_rounded),
        _NavItem('Profil', Icons.person_outline),
      ];
    }
    return const [
      _NavItem('Katalog', Icons.grid_view_rounded),
      _NavItem('Keranjang', Icons.shopping_cart_outlined),
      _NavItem('Pesanan', Icons.receipt_long_outlined),
      _NavItem('Jadwal', Icons.calendar_month_outlined),
      _NavItem('Profil', Icons.person_outline),
    ];
  }

  int get _cartCount => _cart.values.fold(0, (sum, value) => sum + value);

  void _notify(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nav = _navItems;
    final profilePage = ProfileTab(
      roleName: _roleName,
      email: widget.email,
      onRefresh: _loadData,
    );

    final pages = widget.role == 'pemilik'
        ? [
            OwnerOverviewTab(dashboard: _dashboard, onRefresh: _loadData),
            OwnerStockTab(barang: _barang, onRefresh: _loadData),
            OwnerPaymentsTab(invoices: _invoices, onRefresh: _loadData),
            profilePage,
          ]
        : widget.role == 'mandor'
            ? [
                MandorTasksTab(schedules: _schedules, onRefresh: _loadData),
                MandorHistoryTab(schedules: _schedules, onRefresh: _loadData),
                profilePage,
              ]
            : [
                CustomerCatalogTab(
                  barang: _barang,
                  onRefresh: _loadData,
                  onAddToCart: (item) {
                    final id = item['id_barang'] as int;
                    setState(() => _cart[id] = (_cart[id] ?? 0) + 1);
                    _notify('${item['nama_barang']} ditambahkan ke keranjang.');
                  },
                ),
                CustomerCartTab(
                  barang: _barang,
                  cart: _cart,
                  onUpdateQty: (id, qty) => setState(() => _cart[id] = qty),
                  onRemove: (id) => setState(() => _cart.remove(id)),
                  onNotify: _notify,
                  onRefresh: _loadData,
                  onOrderSuccess: () async {
                    setState(() {
                      _cart.clear();
                      _index = 2;
                    });
                    await _loadData();
                  },
                ),
                CustomerOrdersTab(
                  orders: _orders,
                  invoices: _invoices,
                  onNotify: _notify,
                  onRefresh: _loadData,
                ),
                CustomerScheduleTab(
                    schedules: _schedules, onRefresh: _loadData),
                profilePage,
              ];

    return Scaffold(
      appBar: AppBar(
        title: Image.asset('assets/logo-scaffoldsync.png',
            width: 155, height: 46, fit: BoxFit.contain),
        actions: [
          IconButton(
            tooltip: 'Sinkronisasi Data',
            onPressed: _loadData,
            icon: const Icon(Icons.refresh_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CircleAvatar(
              radius: 17,
              backgroundColor: const Color(0xFFE7F0F8),
              child: Text(
                _roleName.substring(0, 1),
                style: const TextStyle(
                    color: AppTheme.navy, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : IndexedStack(index: _index, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: [
          for (var i = 0; i < nav.length; i++)
            NavigationDestination(
              icon: (widget.role == 'pelanggan' && i == 1 && _cartCount > 0)
                  ? Badge(label: Text('$_cartCount'), child: Icon(nav[i].icon))
                  : Icon(nav[i].icon),
              label: nav[i].label,
            ),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);
  final String label;
  final IconData icon;
}
