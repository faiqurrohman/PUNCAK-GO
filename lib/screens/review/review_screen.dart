import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/skeleton_loading.dart';
import '../../models/destination.dart';
import '../../models/review.dart';
import '../../services/auth_service.dart';
import '../../services/review_service.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.destination});

  final Destination destination;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _bookingCodeController = TextEditingController();
  final _commentController = TextEditingController();
  final _authService = AuthService();
  final _reviewService = ReviewService();

  ReviewSummary? _summary;
  int _selectedRating = 5;
  int? _starFilter;
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _prefillUser();
    _loadReviews();
  }

  Future<void> _prefillUser() async {
    if (!_authService.isLoggedIn) return;
    try {
      final profile = await _authService.getCurrentProfile();
      if (mounted && profile != null && _nameController.text.isEmpty) {
        _nameController.text = profile.fullName;
      }
    } catch (_) {}
  }

  Future<void> _loadReviews() async {
    setState(() => _isLoading = true);
    try {
      final summary = await _reviewService.fetchPublishedReviews(
        destinationId: widget.destination.id,
      );
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _submitReview() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      await _reviewService.submitReview(
        destinationId: widget.destination.id,
        visitorName: _nameController.text,
        rating: _selectedRating,
        comment: _commentController.text,
        bookingCode: _bookingCodeController.text,
      );
      _commentController.clear();
      _bookingCodeController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Terima kasih! Ulasan Anda telah dikirim.'),
        ),
      );
      await _loadReviews();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengirim ulasan: ${AppFormatters.formatError(e)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bookingCodeController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final allReviews = summary?.reviews ?? [];
    final filteredReviews = _starFilter == null
        ? allReviews
        : allReviews.where((r) => r.rating == _starFilter).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Ulasan Pengunjung')),
      body: RefreshIndicator(
        onRefresh: _loadReviews,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildRatingOverview(summary, allReviews),
            const SizedBox(height: 16),
            _buildReviewForm(),
            const SizedBox(height: 20),
            Text(
              'Ulasan Wisatawan',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('Semua'),
                    selected: _starFilter == null,
                    onSelected: (_) => setState(() => _starFilter = null),
                  ),
                  const SizedBox(width: 8),
                  for (final star in [5, 4, 3, 2, 1]) ...[
                    ChoiceChip(
                      label: Text('$star ★'),
                      selected: _starFilter == star,
                      onSelected: (_) => setState(() => _starFilter = star),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_isLoading)
              const Column(
                children: [
                  SkeletonBox(height: 96),
                  SizedBox(height: 10),
                  SkeletonBox(height: 96),
                ],
              )
            else if (filteredReviews.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Belum ada ulasan pada filter ini.'),
                ),
              )
            else
              ...filteredReviews.map(_buildReviewTile),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingOverview(ReviewSummary? summary, List<Review> reviews) {
    final total = reviews.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Column(
              children: [
                Icon(
                  Icons.star_rounded,
                  size: 40,
                  color: Colors.amber.shade700,
                ),
                Text(
                  summary == null
                      ? '-'
                      : summary.averageRating.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '$total ulasan',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                children: List.generate(5, (idx) {
                  final star = 5 - idx;
                  final count = reviews.where((r) => r.rating == star).length;
                  final ratio = total == 0 ? 0.0 : count / total;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 26,
                          child: Text(
                            '$star★',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 7,
                              backgroundColor: Colors.grey.shade200,
                              color: Colors.amber.shade700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 20,
                          child: Text(
                            '$count',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewForm() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Bagikan Pengalaman Anda',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final star = index + 1;
                  return IconButton(
                    onPressed: () => setState(() => _selectedRating = star),
                    icon: Icon(
                      star <= _selectedRating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 34,
                      color: Colors.amber.shade700,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Anda',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bookingCodeController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Kode Booking (Opsional)',
                  hintText: 'PR-YYYYMMDD-XXXX',
                  prefixIcon: Icon(Icons.confirmation_number_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _commentController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Komentar Ulasan',
                  hintText:
                      'Ceritakan pengalaman Anda di Wisata Desa Puncak Ratu...',
                  alignLabelWithHint: true,
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Komentar ulasan wajib diisi'
                    : null,
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submitReview,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Kirim Ulasan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReviewTile(Review review) {
    final hasBookingCode =
        review.bookingCode != null && review.bookingCode!.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          review.visitorName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        if (hasBookingCode) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified_rounded,
                                  size: 12,
                                  color: AppTheme.primaryGreen,
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'Terverifikasi',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.primaryGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Text(
                    AppFormatters.formatDate(review.createdAt),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: List.generate(
                  5,
                  (i) => Icon(
                    i < review.rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 17,
                    color: Colors.amber.shade700,
                  ),
                ),
              ),
              if (review.comment != null && review.comment!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  review.comment!,
                  style: const TextStyle(height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
