import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/review.dart';
import '../../models/user_profile.dart';
import '../../services/desktop_staff_service.dart';

class ReviewModerationWindow extends StatefulWidget {
  const ReviewModerationWindow({
    super.key,
    required this.profile,
    this.destinationId,
  });

  final UserProfile profile;
  final String? destinationId;

  @override
  State<ReviewModerationWindow> createState() => _ReviewModerationWindowState();
}

class _ReviewModerationWindowState extends State<ReviewModerationWindow> {
  final _staffService = DesktopStaffService();

  List<Review> _reviews = [];
  bool _isLoading = true;
  String _filter = 'all'; // 'all', 'published', 'hidden'

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    if (!widget.profile.isPengelola) return;
    setState(() => _isLoading = true);
    try {
      final list = await _staffService.fetchAllReviews(widget.destinationId);
      if (!mounted) return;
      setState(() {
        _reviews = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat ulasan: $e')),
      );
    }
  }

  Future<void> _togglePublish(Review review, bool newValue) async {
    try {
      await _staffService.setReviewPublished(
        reviewId: review.id,
        isPublished: newValue,
      );
      await _loadReviews();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newValue
                ? 'Ulasan dari ${review.visitorName} dipublikasikan.'
                : 'Ulasan dari ${review.visitorName} disembunyikan.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memoderasi ulasan: $e')),
      );
    }
  }

  List<Review> get _filteredReviews {
    return switch (_filter) {
      'published' => _reviews.where((r) => r.isPublished).toList(),
      'hidden' => _reviews.where((r) => !r.isPublished).toList(),
      _ => _reviews,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.profile.isPengelola) {
      return const Center(
        child: Text('Akses ditolak: Halaman ini khusus peran Pengelola.'),
      );
    }

    final items = _filteredReviews;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Moderasi Ulasan Pengunjung',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Kontrol visibilitas ulasan wisatawan yang tampil di aplikasi mobile.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                ],
              ),
              Row(
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'all', label: Text('Semua')),
                      ButtonSegment(
                        value: 'published',
                        label: Text('Dipublikasikan'),
                      ),
                      ButtonSegment(
                        value: 'hidden',
                        label: Text('Disembunyikan'),
                      ),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (set) {
                      setState(() => _filter = set.first);
                    },
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _loadReviews,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Card(
                    child: items.isEmpty
                        ? const Center(
                            child: Text('Tidak ada ulasan pada filter ini.'),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(8),
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final review = items[index];
                              return ListTile(
                                title: Row(
                                  children: [
                                    Text(
                                      review.visitorName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    ...List.generate(
                                      5,
                                      (i) => Icon(
                                        i < review.rating
                                            ? Icons.star_rounded
                                            : Icons.star_border_rounded,
                                        size: 16,
                                        color: Colors.amber.shade700,
                                      ),
                                    ),
                                    if (review.bookingCode != null &&
                                        review.bookingCode!.isNotEmpty) ...[
                                      const SizedBox(width: 10),
                                      Chip(
                                        label: Text(
                                          review.bookingCode!,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                        side: BorderSide.none,
                                      ),
                                    ],
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '${review.comment ?? '-'}\n'
                                    'Dikirim: ${AppFormatters.formatDate(review.createdAt)}',
                                  ),
                                ),
                                isThreeLine: true,
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      review.isPublished
                                          ? 'Publik'
                                          : 'Tersembunyi',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: review.isPublished
                                            ? AppTheme.primaryGreen
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Switch(
                                      value: review.isPublished,
                                      onChanged: (v) =>
                                          _togglePublish(review, v),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
