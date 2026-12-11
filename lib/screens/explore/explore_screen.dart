import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/skeleton_loading.dart';
import '../../models/facility.dart';
import '../../services/destination_service.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, this.destinationId});

  final String? destinationId;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _destinationService = DestinationService();
  final _searchController = TextEditingController();

  List<Facility> _facilities = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFacilities();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFacilities() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final list = await _destinationService.fetchFacilities(
        destinationId: widget.destinationId,
      );
      if (!mounted) return;
      setState(() {
        _facilities = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = AppFormatters.formatError(e);
      });
    }
  }

  void _showFacilityDetail(Facility facility) {
    final fallbackIcon = _iconForCategory(facility.category);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _FacilityImage(
                facility: facility,
                fallbackIcon: fallbackIcon,
                height: 210,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Chip(
                  label: Text(facility.category.label),
                  backgroundColor: AppTheme.primaryGreen.withValues(alpha: 0.1),
                  side: BorderSide.none,
                ),
                const SizedBox(width: 8),
                Chip(
                  label: Text(
                    facility.isAvailable ? 'Tersedia' : 'Sedang Tutup',
                  ),
                  backgroundColor: facility.isAvailable
                      ? Colors.green.shade50
                      : Colors.grey.shade200,
                  side: BorderSide.none,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              facility.title,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              facility.description ??
                  'Informasi lengkap tersedia di area Wisata Desa Puncak Ratu.',
              style: const TextStyle(
                color: AppTheme.textMuted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: FacilityCategory.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Jelajah Puncak Ratu'),
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber.shade300,
            tabs: FacilityCategory.values
                .map(
                  (cat) => Tab(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(cat.label),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        body: _isLoading
            ? const SkeletonCardList(itemCount: 4, cardHeight: 180)
            : _error != null
                ? EmptyStateView(
                    icon: Icons.cloud_off_rounded,
                    title: 'Gagal Memuat Data',
                    subtitle: _error,
                    actionLabel: 'Coba Lagi',
                    onAction: _loadFacilities,
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Cari spot foto, fasilitas, atau UMKM...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {});
                                    },
                                    icon: const Icon(Icons.clear_rounded),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          children: FacilityCategory.values
                              .map((cat) => _buildCategoryList(cat))
                              .toList(),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildCategoryList(FacilityCategory category) {
    final query = _searchController.text.trim().toLowerCase();
    final items = _facilities.where((f) {
      if (f.category != category) return false;
      if (query.isEmpty) return true;
      return f.title.toLowerCase().contains(query) ||
          (f.description?.toLowerCase().contains(query) ?? false);
    }).toList();

    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadFacilities,
        child: ListView(
          children: [
            const SizedBox(height: 80),
            EmptyStateView(
              icon: _iconForCategory(category),
              title: query.isEmpty
                  ? 'Belum Ada Data ${category.label}'
                  : 'Pencarian Tidak Ditemukan',
              subtitle: query.isEmpty
                  ? 'Data akan tampil setelah diperbarui oleh pengelola.'
                  : 'Coba kata kunci lain di kategori ${category.label}.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFacilities,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _FacilityCard(
          facility: items[index],
          fallbackIcon: _iconForCategory(category),
          onTap: () => _showFacilityDetail(items[index]),
        ),
      ),
    );
  }

  IconData _iconForCategory(FacilityCategory category) {
    return switch (category) {
      FacilityCategory.dayaTarik => Icons.photo_camera_outlined,
      FacilityCategory.fasilitas => Icons.deck_outlined,
      FacilityCategory.kulinerUmkm => Icons.storefront_outlined,
    };
  }
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({
    required this.facility,
    required this.fallbackIcon,
    required this.onTap,
  });

  final Facility facility;
  final IconData fallbackIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: _FacilityImage(
                facility: facility,
                fallbackIcon: fallbackIcon,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryGreen.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          facility.category.label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primaryGreen,
                          ),
                        ),
                      ),
                      const Text(
                        'Lihat Detail →',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.primaryGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    facility.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  if (facility.description != null &&
                      facility.description!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      facility.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppTheme.textMuted,
                            height: 1.4,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilityImage extends StatelessWidget {
  const _FacilityImage({
    required this.facility,
    required this.fallbackIcon,
    this.height,
  });

  final Facility facility;
  final IconData fallbackIcon;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final assetPath = facility.resolvedAssetPath;
    if (assetPath != null) {
      return Image.asset(
        assetPath,
        width: double.infinity,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            _PlaceholderBanner(icon: fallbackIcon, height: height ?? 120),
      );
    }

    final url = facility.imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        width: double.infinity,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            _PlaceholderBanner(icon: fallbackIcon, height: height ?? 120),
      );
    }

    return _PlaceholderBanner(icon: fallbackIcon, height: height ?? 120);
  }
}

class _PlaceholderBanner extends StatelessWidget {
  const _PlaceholderBanner({required this.icon, this.height = 120});

  final IconData icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primaryGreen.withValues(alpha: 0.1),
            AppTheme.secondaryGreen.withValues(alpha: 0.05),
          ],
        ),
      ),
      child: Center(
        child: Icon(icon, size: 46, color: AppTheme.primaryGreen),
      ),
    );
  }
}
