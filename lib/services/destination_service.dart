import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/destination.dart';
import '../models/facility.dart';
import '../models/ticket_type.dart';
import 'supabase_service.dart';

class DestinationService {
  SupabaseClient get _client => SupabaseService.client;

  Future<Destination?> fetchDestination() async {
    final data = await _client
        .from('destinations')
        .select()
        .limit(1)
        .maybeSingle();

    if (data == null) return null;
    return Destination.fromMap(data);
  }

  Future<List<TicketType>> fetchActiveTickets({String? destinationId}) async {
    var query = _client
        .from('ticket_types')
        .select()
        .eq('is_active', true);

    if (destinationId != null) {
      query = query.eq('destination_id', destinationId);
    }

    final data = await query.order('price', ascending: true);
    return (data as List<dynamic>)
        .map((e) => TicketType.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Facility>> fetchFacilities({String? destinationId}) async {
    var query = _client
        .from('facilities')
        .select()
        .eq('is_available', true);

    if (destinationId != null) {
      query = query.eq('destination_id', destinationId);
    }

    final data = await query.order('title', ascending: true);
    return (data as List<dynamic>)
        .map((e) => Facility.fromMap(e as Map<String, dynamic>))
        .toList();
  }
}
