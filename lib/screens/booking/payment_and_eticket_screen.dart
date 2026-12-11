import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/booking.dart';
import '../../models/destination.dart';
import '../../services/auth_service.dart';
import '../../services/booking_service.dart';
import '../../services/destination_service.dart';

class PaymentAndETicketScreen extends StatefulWidget {
  const PaymentAndETicketScreen({
    super.key,
    required this.booking,
    this.destination,
  });

  final Booking booking;
  final Destination? destination;

  @override
  State<PaymentAndETicketScreen> createState() =>
      _PaymentAndETicketScreenState();
}

class _PaymentAndETicketScreenState extends State<PaymentAndETicketScreen> {
  final _authService = AuthService();
  final _bookingService = BookingService();
  final _destinationService = DestinationService();
  final _picker = ImagePicker();
  final _ticketBoundaryKey = GlobalKey();

  late Booking _booking;
  Destination? _destination;
  XFile? _pickedFile;
  Uint8List? _previewBytes;
  String? _signedProofUrl;
  bool _isUploading = false;
  bool _isRefreshing = false;
  bool _isSharing = false;
  bool _isCancelling = false;

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
    _destination = widget.destination;
    _loadExtras();
  }

  Future<void> _loadExtras() async {
    try {
      if (_destination == null) {
        final dest = await _destinationService.fetchDestination();
        if (mounted && dest != null) {
          setState(() => _destination = dest);
        }
      }
      if (_booking.paymentProofUrl != null) {
        final signed = await _bookingService.getPaymentProofSignedUrl(
          _booking.paymentProofUrl,
        );
        if (mounted && signed != null) {
          setState(() => _signedProofUrl = signed);
        }
      }
    } catch (_) {}
  }

  Future<void> _refreshStatus() async {
    setState(() => _isRefreshing = true);
    try {
      final latest = await _bookingService.checkETicket(
        bookingCode: _booking.bookingCode,
        visitorPhone: _booking.visitorPhone,
      );
      if (mounted && latest != null) {
        setState(() => _booking = latest);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui status: ${AppFormatters.formatError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _pickProof(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedFile = picked;
        _previewBytes = bytes;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal memilih gambar bukti bayar.')),
        );
      }
    }
  }

  Future<void> _uploadProof() async {
    final file = _pickedFile;
    if (file == null) return;

    setState(() => _isUploading = true);
    try {
      final updated = await _bookingService.uploadAndAttachPaymentProof(
        booking: _booking,
        imageFile: file,
      );
      if (!mounted) return;
      setState(() {
        _booking = updated;
        _pickedFile = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bukti pembayaran berhasil diunggah. Menunggu verifikasi pengelola.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengunggah bukti bayar: ${AppFormatters.formatError(e)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _shareETicket() async {
    setState(() => _isSharing = true);
    try {
      final boundary = _ticketBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        await SharePlus.instance.share(
          ShareParams(
            text: 'E-Ticket Wisata Desa Puncak Ratu\n'
                'Kode Booking: ${_booking.bookingCode}\n'
                'Nama: ${_booking.visitorName}\n'
                'Tanggal: ${AppFormatters.formatDate(_booking.visitDate)}\n'
                'Jumlah: ${_booking.quantity} tiket',
          ),
        );
        return;
      }

      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'image/png',
              name: '${_booking.bookingCode}.png',
            ),
          ],
          text: 'E-Ticket Wisata Desa Puncak Ratu (${_booking.bookingCode})',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membagikan E-Ticket: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Future<void> _shareOrSaveQris(String qrisUrl) async {
    try {
      final response = await http.get(Uri.parse(qrisUrl));
      if (response.statusCode != 200) {
        throw StateError('HTTP ${response.statusCode}');
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              response.bodyBytes,
              mimeType: 'image/png',
              name: 'QRIS_Puncak_Ratu.png',
            ),
          ],
          text: 'QRIS Resmi Wisata Desa Puncak Ratu (${_booking.bookingCode})',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengunduh gambar QRIS: $e')),
        );
      }
    }
  }

  Future<void> _copyBookingCode() async {
    await Clipboard.setData(ClipboardData(text: _booking.bookingCode));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Kode booking ${_booking.bookingCode} disalin')),
    );
  }

  Future<void> _confirmViaWhatsApp() async {
    final number = _destination?.whatsappNumber ?? '';
    final message =
        'Halo pengelola Wisata Desa Puncak Ratu, saya ingin konfirmasi pembayaran tiket:\n'
        'Kode Booking: ${_booking.bookingCode}\n'
        'Nama: ${_booking.visitorName}\n'
        'Tanggal Kunjungan: ${AppFormatters.formatDate(_booking.visitDate)}\n'
        'Jumlah: ${_booking.quantity} tiket\n'
        'Total: ${AppFormatters.formatRupiah(_booking.totalAmount)}';

    await AppFormatters.openWhatsApp(
      context,
      rawNumber: number,
      message: message,
    );
  }

  Future<void> _cancelBooking() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Pesanan?'),
        content: Text(
          'Pesanan ${_booking.bookingCode} akan dibatalkan dan tidak dapat dilanjutkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _isCancelling = true);
    try {
      final updated = await _bookingService.cancelBooking(_booking);
      if (!mounted) return;
      setState(() {
        _booking = updated;
        _pickedFile = null;
        _previewBytes = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pesanan ${_booking.bookingCode} dibatalkan.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppFormatters.formatError(e))),
      );
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isExpired = _booking.isExpired;
    final canUploadProof = !isExpired &&
        (_booking.status == BookingStatus.pendingPayment ||
            _booking.status == BookingStatus.waitingVerify);
    final canCancel = _booking.status == BookingStatus.pendingPayment &&
        _authService.isLoggedIn;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran & E-Ticket'),
        actions: [
          IconButton(
            tooltip: 'Perbarui Status',
            onPressed: _isRefreshing ? null : _refreshStatus,
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BookingProgressStepper(
              status: _booking.status,
              isExpired: isExpired,
            ),
            const SizedBox(height: 14),
            RepaintBoundary(
              key: _ticketBoundaryKey,
              child: _buildETicketCard(),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _isSharing ? null : _shareETicket,
              icon: _isSharing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.share_outlined),
              label: const Text('Bagikan / Simpan E-Ticket'),
            ),
            const SizedBox(height: 16),
            if (_booking.status != BookingStatus.cancelled && !isExpired) ...[
              _buildPaymentSection(canUploadProof),
              const SizedBox(height: 14),
            ],
            OutlinedButton.icon(
              onPressed: _confirmViaWhatsApp,
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Konfirmasi via WhatsApp Pengelola'),
            ),
            if (canCancel) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _isCancelling ? null : _cancelBooking,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade300),
                ),
                icon: _isCancelling
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cancel_outlined),
                label: Text(
                  _isCancelling ? 'Membatalkan...' : 'Batalkan Pesanan',
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildETicketCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'E-TICKET RESMI',
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  BookingStatusBadge(
                    status: _booking.status,
                    isExpired: _booking.isExpired,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.green.shade100),
                ),
                child: QrImageView(
                  data: _booking.bookingCode,
                  version: QrVersions.auto,
                  size: 148,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: AppTheme.primaryGreen,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: AppTheme.textDark,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.primaryGreen.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kode Booking',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _booking.bookingCode,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: AppTheme.primaryGreen,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Salin Kode Booking',
                    onPressed: _copyBookingCode,
                    icon: const Icon(Icons.copy_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 22),
            _DetailRow(
              label: 'Jenis Tiket',
              value: _booking.ticketTypeName ?? 'Tiket Wisata Puncak Ratu',
            ),
            _DetailRow(label: 'Nama Pengunjung', value: _booking.visitorName),
            _DetailRow(label: 'No. HP', value: _booking.visitorPhone),
            _DetailRow(
              label: 'Tanggal Kunjungan',
              value: AppFormatters.formatDate(_booking.visitDate),
            ),
            _DetailRow(
              label: 'Jumlah Tiket',
              value: '${_booking.quantity} tiket',
            ),
            _DetailRow(
              label: 'Metode Bayar',
              value: _booking.paymentMethod,
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Tagihan',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                Text(
                  AppFormatters.formatRupiah(_booking.totalAmount),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: AppTheme.primaryGreen,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentSection(bool canUploadProof) {
    final qrisUrl = _destination?.qrisImageUrl;
    final hasQris = qrisUrl != null && qrisUrl.trim().isNotEmpty;
    final instructions = _destination?.paymentInstructions ??
        'Lakukan transfer sesuai total tagihan melalui QRIS atau E-Wallet resmi Wisata Desa Puncak Ratu, lalu unggah bukti transfer Anda.';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pembayaran & Bukti Transfer',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 10),
            if (hasQris) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  qrisUrl,
                  height: 240,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => _QrisFallbackBox(),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _shareOrSaveQris(qrisUrl),
                icon: const Icon(Icons.download_outlined),
                label: const Text('Simpan / Bagikan Gambar QRIS'),
              ),
              const SizedBox(height: 12),
            ] else ...[
              _QrisFallbackBox(),
              const SizedBox(height: 12),
            ],
            Text(
              instructions,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textMuted,
                    height: 1.4,
                  ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Tips bayar di HP yang sama: Simpan/bagikan gambar QRIS di atas, buka aplikasi DANA/GoPay/OVO/m-Banking, lalu pilih menu Scan dari Galeri.',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
            ),
            if (_booking.paymentProofUrl != null &&
                _booking.paymentProofUrl!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          color: AppTheme.primaryGreen,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Bukti pembayaran sudah terkirim ke sistem.',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    if (_signedProofUrl != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          _signedProofUrl!,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (_previewBytes != null) ...[
              const SizedBox(height: 14),
              const Text(
                'Preview Bukti Pembayaran Baru:',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  _previewBytes!,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ],
            if (canUploadProof) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () => _pickProof(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Pilih Galeri'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () => _pickProof(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Kamera'),
                    ),
                  ),
                ],
              ),
              if (_pickedFile != null) ...[
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _isUploading ? null : _uploadProof,
                  icon: _isUploading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(
                    _isUploading ? 'Mengunggah...' : 'Unggah Bukti Pembayaran',
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _BookingProgressStepper extends StatelessWidget {
  const _BookingProgressStepper({
    required this.status,
    this.isExpired = false,
  });

  final BookingStatus status;
  final bool isExpired;

  @override
  Widget build(BuildContext context) {
    if (isExpired) {
      return Card(
        color: Colors.grey.shade100,
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.event_busy_rounded, color: Color(0xFF4B5563)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Pesanan ini sudah melewati tanggal kunjungan tanpa pembayaran. Silakan buat pesanan baru bila ingin berkunjung.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (status == BookingStatus.cancelled) {
      return Card(
        color: Colors.red.shade50,
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.cancel_outlined, color: Color(0xFF991B1B)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Pesanan ini telah dibatalkan. Silakan buat pesanan baru bila ingin berkunjung.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentStep = switch (status) {
      BookingStatus.pendingPayment => 1,
      BookingStatus.waitingVerify => 2,
      BookingStatus.confirmed => 3,
      BookingStatus.visited => 4,
      BookingStatus.cancelled => 0,
    };

    const labels = ['Pesan', 'Bayar', 'Verifikasi', 'Check-In'];

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          children: List.generate(labels.length, (i) {
            final stepNumber = i + 1;
            final done = stepNumber <= currentStep;
            return Expanded(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 13,
                    backgroundColor:
                        done ? AppTheme.primaryGreen : Colors.grey.shade300,
                    foregroundColor: Colors.white,
                    child: done
                        ? const Icon(Icons.check, size: 15)
                        : Text(
                            '$stepNumber',
                            style: const TextStyle(fontSize: 11),
                          ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: done ? FontWeight.bold : FontWeight.normal,
                      color: done ? AppTheme.primaryGreen : AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _QrisFallbackBox extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: const Column(
        children: [
          Icon(Icons.qr_code_2_rounded, size: 64, color: AppTheme.primaryGreen),
          SizedBox(height: 8),
          Text(
            'QRIS Resmi Wisata Desa Puncak Ratu',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 4),
          Text(
            'Gambar QRIS belum diunggah pengelola. Hubungi WhatsApp pengelola atau bayar sesuai instruksi.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }
}
