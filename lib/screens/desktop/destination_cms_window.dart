import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/destination.dart';
import '../../models/facility.dart';
import '../../models/ticket_type.dart';
import '../../models/user_profile.dart';
import '../../services/desktop_staff_service.dart';
import '../../services/destination_service.dart';

class DestinationCMSWindow extends StatefulWidget {
  const DestinationCMSWindow({
    super.key,
    required this.profile,
    required this.destination,
    required this.onDestinationUpdated,
  });

  final UserProfile profile;
  final Destination? destination;
  final ValueChanged<Destination> onDestinationUpdated;

  @override
  State<DestinationCMSWindow> createState() => _DestinationCMSWindowState();
}

class _DestinationCMSWindowState extends State<DestinationCMSWindow> {
  final _staffService = DesktopStaffService();
  final _destinationService = DestinationService();
  final _picker = ImagePicker();

  final _profileFormKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _mapsCtrl = TextEditingController();
  final _waCtrl = TextEditingController();
  final _payInstCtrl = TextEditingController();

  Destination? _destination;
  List<TicketType> _tickets = [];
  List<Facility> _facilities = [];
  bool _isLoading = true;
  bool _isSavingProfile = false;
  bool _isUploadingQris = false;

  @override
  void initState() {
    super.initState();
    _destination = widget.destination;
    _populateProfileFields();
    _loadCmsData();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _taglineCtrl.dispose();
    _descCtrl.dispose();
    _addressCtrl.dispose();
    _hoursCtrl.dispose();
    _mapsCtrl.dispose();
    _waCtrl.dispose();
    _payInstCtrl.dispose();
    super.dispose();
  }

  void _populateProfileFields() {
    final d = _destination;
    if (d == null) return;
    _nameCtrl.text = d.name;
    _taglineCtrl.text = d.tagline ?? '';
    _descCtrl.text = d.description ?? '';
    _addressCtrl.text = d.address ?? '';
    _hoursCtrl.text = d.operatingHours ?? '';
    _mapsCtrl.text = d.mapsUrl ?? '';
    _waCtrl.text = d.whatsappNumber ?? '';
    _payInstCtrl.text = d.paymentInstructions ?? '';
  }

  Future<void> _loadCmsData() async {
    if (!widget.profile.isPengelola) return;
    setState(() => _isLoading = true);
    try {
      final dest = _destination ?? await _destinationService.fetchDestination();
      if (dest != null) {
        _destination = dest;
        _populateProfileFields();
        final results = await Future.wait([
          _staffService.fetchAllTickets(dest.id),
          _staffService.fetchAllFacilities(dest.id),
        ]);
        if (!mounted) return;
        setState(() {
          _tickets = results[0] as List<TicketType>;
          _facilities = results[1] as List<Facility>;
          _isLoading = false;
        });
      } else if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnack('Gagal memuat data CMS: $e');
    }
  }

  Future<void> _saveProfile() async {
    final dest = _destination;
    if (dest == null || !_profileFormKey.currentState!.validate()) return;

    setState(() => _isSavingProfile = true);
    try {
      final updated = await _staffService.updateDestination(
        destinationId: dest.id,
        name: _nameCtrl.text,
        tagline: _taglineCtrl.text,
        description: _descCtrl.text,
        address: _addressCtrl.text,
        operatingHours: _hoursCtrl.text,
        mapsUrl: _mapsCtrl.text,
        whatsappNumber: _waCtrl.text,
        paymentInstructions: _payInstCtrl.text,
      );
      if (updated != null && mounted) {
        setState(() => _destination = updated);
        widget.onDestinationUpdated(updated);
        _showSnack('Profil destinasi berhasil diperbarui.');
      }
    } catch (e) {
      _showSnack('Gagal memperbarui profil: $e');
    } finally {
      if (mounted) setState(() => _isSavingProfile = false);
    }
  }

  Future<void> _uploadQris() async {
    final dest = _destination;
    if (dest == null) return;

    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (picked == null) return;

    setState(() => _isUploadingQris = true);
    try {
      final publicUrl = await _staffService.uploadPublicAsset(
        file: picked,
        folder: 'qris',
      );
      final updated = await _staffService.updateDestination(
        destinationId: dest.id,
        name: _nameCtrl.text,
        tagline: _taglineCtrl.text,
        description: _descCtrl.text,
        address: _addressCtrl.text,
        operatingHours: _hoursCtrl.text,
        mapsUrl: _mapsCtrl.text,
        whatsappNumber: _waCtrl.text,
        paymentInstructions: _payInstCtrl.text,
        qrisImageUrl: publicUrl,
      );
      if (updated != null && mounted) {
        setState(() => _destination = updated);
        widget.onDestinationUpdated(updated);
        _showSnack('Gambar QRIS resmi berhasil diunggah.');
      }
    } catch (e) {
      _showSnack('Gagal mengunggah QRIS: $e');
    } finally {
      if (mounted) setState(() => _isUploadingQris = false);
    }
  }

  Future<void> _openTicketDialog([TicketType? existing]) async {
    final dest = _destination;
    if (dest == null) return;

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(0) : '',
    );
    bool isActive = existing?.isActive ?? true;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Tambah Tiket' : 'Edit Tiket'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Nama Tiket'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Nama tiket wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga (Rupiah)',
                    ),
                    validator: (v) {
                      final parsed = double.tryParse(v ?? '');
                      if (parsed == null || parsed < 0) {
                        return 'Masukkan harga yang valid';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Deskripsi'),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tiket Aktif'),
                    value: isActive,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        await _staffService.upsertTicketType(
          id: existing?.id,
          destinationId: dest.id,
          name: nameCtrl.text,
          description: descCtrl.text,
          price: double.parse(priceCtrl.text.trim()),
          isActive: isActive,
        );
        await _loadCmsData();
        _showSnack('Data tiket berhasil disimpan.');
      } catch (e) {
        _showSnack('Gagal menyimpan tiket: $e');
      }
    }

    nameCtrl.dispose();
    descCtrl.dispose();
    priceCtrl.dispose();
  }

  Future<void> _deleteTicket(TicketType ticket) async {
    final ok = await _confirmDelete(
      'Hapus Tiket',
      'Hapus kategori tiket "${ticket.name}"? Jika tiket sudah pernah dipesan, nonaktifkan saja agar riwayat tetap aman.',
    );
    if (!ok) return;

    try {
      await _staffService.deleteTicketType(ticket.id);
      await _loadCmsData();
      _showSnack('Tiket berhasil dihapus.');
    } catch (_) {
      _showSnack(
        'Tiket tidak dapat dihapus karena sudah terhubung dengan reservasi. Nonaktifkan saja status aktifnya.',
      );
    }
  }

  Future<void> _openFacilityDialog([Facility? existing]) async {
    final dest = _destination;
    if (dest == null) return;

    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    var category = existing?.category ?? FacilityCategory.dayaTarik;
    bool isAvailable = existing?.isAvailable ?? true;
    String? imageUrl = existing?.imageUrl;
    bool uploadingImage = false;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Tambah Fasilitas / UMKM' : 'Edit Fasilitas / UMKM',
          ),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Judul Item'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Judul wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<FacilityCategory>(
                    isExpanded: true,
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: FacilityCategory.values
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(c.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Deskripsi'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          imageUrl != null && imageUrl!.isNotEmpty
                              ? 'Foto sudah terunggah'
                              : 'Belum ada foto',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: uploadingImage
                            ? null
                            : () async {
                                final file = await _picker.pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 85,
                                );
                                if (file == null) return;
                                setDialogState(() => uploadingImage = true);
                                try {
                                  final url =
                                      await _staffService.uploadPublicAsset(
                                    file: file,
                                    folder: 'facilities',
                                  );
                                  setDialogState(() {
                                    imageUrl = url;
                                    uploadingImage = false;
                                  });
                                } catch (_) {
                                  setDialogState(() => uploadingImage = false);
                                }
                              },
                        icon: const Icon(Icons.upload_file_outlined, size: 18),
                        label: Text(
                          uploadingImage ? 'Mengunggah...' : 'Unggah Foto',
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tersedia untuk Pengunjung'),
                    value: isAvailable,
                    onChanged: (v) => setDialogState(() => isAvailable = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: uploadingImage
                  ? null
                  : () {
                      if (formKey.currentState!.validate()) {
                        Navigator.pop(ctx, true);
                      }
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        await _staffService.upsertFacility(
          id: existing?.id,
          destinationId: dest.id,
          title: titleCtrl.text,
          category: category,
          description: descCtrl.text,
          imageUrl: imageUrl,
          isAvailable: isAvailable,
        );
        await _loadCmsData();
        _showSnack('Data fasilitas/UMKM berhasil disimpan.');
      } catch (e) {
        _showSnack('Gagal menyimpan fasilitas/UMKM: $e');
      }
    }

    titleCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _deleteFacility(Facility facility) async {
    final ok = await _confirmDelete(
      'Hapus Item',
      'Hapus "${facility.title}" dari katalog wisata?',
    );
    if (!ok) return;

    try {
      await _staffService.deleteFacility(facility.id);
      await _loadCmsData();
      _showSnack('Item berhasil dihapus.');
    } catch (e) {
      _showSnack('Gagal menghapus item: $e');
    }
  }

  Future<bool> _confirmDelete(String title, String body) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return res == true;
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.profile.isPengelola) {
      return const Center(
        child: Text('Akses ditolak: Halaman ini khusus peran Pengelola.'),
      );
    }

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return DefaultTabController(
      length: 3,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'CMS Profil Wisata, Harga Tiket & UMKM',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            const TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: 'Profil Destinasi & QRIS'),
                Tab(text: 'Harga Tiket'),
                Tab(text: 'Fasilitas, Daya Tarik & UMKM'),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: TabBarView(
                children: [
                  _buildProfileAndQrisTab(),
                  _buildTicketManagerTab(),
                  _buildFacilityManagerTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileAndQrisTab() {
    final qrisUrl = _destination?.qrisImageUrl;

    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _profileFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _nameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Nama Wisata'),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Nama wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _taglineCtrl,
                        decoration: const InputDecoration(labelText: 'Tagline'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _descCtrl,
                        maxLines: 3,
                        decoration:
                            const InputDecoration(labelText: 'Deskripsi'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _addressCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Alamat Lengkap'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _hoursCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Jam Operasional',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _mapsCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Tautan Google Maps',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _waCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nomor WhatsApp Business',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _payInstCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Instruksi Pembayaran',
                        ),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: _isSavingProfile ? null : _saveProfile,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(
                          _isSavingProfile ? 'Menyimpan...' : 'Simpan Profil',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 2,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Gambar QRIS Resmi',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      height: 240,
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceTint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: qrisUrl != null && qrisUrl.isNotEmpty
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                qrisUrl,
                                fit: BoxFit.contain,
                              ),
                            )
                          : const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.qr_code_2_rounded,
                                    size: 56,
                                    color: AppTheme.primaryGreen,
                                  ),
                                  SizedBox(height: 8),
                                  Text('QRIS belum diunggah'),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _isUploadingQris ? null : _uploadQris,
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: Text(
                        _isUploadingQris
                            ? 'Mengunggah QRIS...'
                            : 'Unggah / Ganti QRIS',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketManagerTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: () => _openTicketDialog(),
            icon: const Icon(Icons.add),
            label: const Text('Tambah Kategori Tiket'),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Card(
            child: _tickets.isEmpty
                ? const Center(child: Text('Belum ada kategori tiket.'))
                : ListView.separated(
                    itemCount: _tickets.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final t = _tickets[index];
                      return ListTile(
                        title: Row(
                          children: [
                            Text(
                              t.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 8),
                            Chip(
                              label: Text(
                                t.isActive ? 'Aktif' : 'Nonaktif',
                                style: const TextStyle(fontSize: 11),
                              ),
                              backgroundColor: t.isActive
                                  ? Colors.green.shade50
                                  : Colors.grey.shade200,
                              side: BorderSide.none,
                            ),
                          ],
                        ),
                        subtitle: Text(
                          '${AppFormatters.formatRupiah(t.price)} • ${t.description ?? '-'}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit',
                              onPressed: () => _openTicketDialog(t),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Hapus',
                              onPressed: () => _deleteTicket(t),
                              icon: Icon(
                                Icons.delete_outline,
                                color: Colors.red.shade700,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildFacilityManagerTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: () => _openFacilityDialog(),
            icon: const Icon(Icons.add),
            label: const Text('Tambah Fasilitas / UMKM'),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Card(
            child: _facilities.isEmpty
                ? const Center(child: Text('Belum ada data fasilitas/UMKM.'))
                : ListView.separated(
                    itemCount: _facilities.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final f = _facilities[index];
                      return ListTile(
                        title: Row(
                          children: [
                            Text(
                              f.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 8),
                            Chip(
                              label: Text(
                                f.category.label,
                                style: const TextStyle(fontSize: 11),
                              ),
                              side: BorderSide.none,
                            ),
                            const SizedBox(width: 6),
                            if (!f.isAvailable)
                              Chip(
                                label: const Text(
                                  'Nonaktif',
                                  style: TextStyle(fontSize: 11),
                                ),
                                backgroundColor: Colors.grey.shade200,
                                side: BorderSide.none,
                              ),
                          ],
                        ),
                        subtitle: Text(f.description ?? '-'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit',
                              onPressed: () => _openFacilityDialog(f),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Hapus',
                              onPressed: () => _deleteFacility(f),
                              icon: Icon(
                                Icons.delete_outline,
                                color: Colors.red.shade700,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
