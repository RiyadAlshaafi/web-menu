import 'dart:convert';

import 'package:http/http.dart' as http;

/// Public routing information from the main server. It never contains a session or secret key.
class CafeRoute {
  const CafeRoute({
    required this.restaurantId,
    required this.serverId,
    required this.slot,
    required this.generation,
    required this.state,
    required this.url,
    required this.key,
    this.jobId,
  });

  final String restaurantId;
  final int serverId;
  final int slot;
  final int generation;
  final String state;
  final String url;
  final String key;
  final String? jobId;

  bool get blocked => state != 'active';

  factory CafeRoute.fromJson(
    Map<String, dynamic> json, {
    required String mainUrl,
    required String mainKey,
  }) {
    final id = json['restaurant_id'];
    final server = json['server_id'];
    final slot = json['slot'];
    final generation = json['generation'];
    final state = json['state'];
    if (id is! String ||
        !RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(id) ||
        server is! int ||
        server < 1 ||
        server > 99 ||
        slot is! int ||
        slot < 1 ||
        slot > 8 ||
        generation is! int ||
        generation < 0 ||
        !const ['active', 'preparing', 'frozen'].contains(state)) {
      throw const FormatException('Invalid cafe route');
    }
    final url = server == 1 ? mainUrl : json['url'];
    final key = server == 1 ? mainKey : json['publishable_key'];
    if (url is! String ||
        key is! String ||
        key.isEmpty ||
        (server != 1 &&
            (!RegExp(r'^https://[a-z0-9-]+\.supabase\.co$').hasMatch(url) ||
                !RegExp(r'^sb_publishable_[A-Za-z0-9_-]+$').hasMatch(key)))) {
      throw const FormatException('Invalid cafe destination');
    }
    return CafeRoute(
      restaurantId: id,
      serverId: server,
      slot: slot,
      generation: generation,
      state: state as String,
      url: url,
      key: key,
      jobId: json['job_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'restaurant_id': restaurantId,
    'server_id': serverId,
    'slot': slot,
    'generation': generation,
    'state': state,
    'url': url,
    'publishable_key': key,
    'job_id': jobId,
  };
}

class CafeRouteUnavailable implements Exception {
  const CafeRouteUnavailable();
}

/// Null means this café has never been routed; any invalid/unavailable answer fails closed.
Future<CafeRoute?> resolveCafeRoute({
  required String mainUrl,
  required String mainKey,
  String? restaurantId,
  required int serverId,
  int? slot,
  http.Client? client,
}) async {
  final connection = client ?? http.Client();
  try {
    final request =
        http.Request(
            'POST',
            Uri.parse('$mainUrl/rest/v1/rpc/resolve_cafe_route'),
          )
          ..followRedirects = false
          ..headers.addAll({
            'apikey': mainKey,
            'Content-Type': 'application/json',
          })
          ..body = jsonEncode({
            'p_restaurant_id': restaurantId,
            'p_server_id': serverId,
            'p_slot': slot,
          });
    final response = await http.Response.fromStream(
      await connection.send(request),
    ).timeout(const Duration(seconds: 8));
    // Allows upgrading a server that predates the routing migration. A known generation is
    // checked separately and never replaced by a missing route.
    if (response.statusCode == 404) {
      final missing = jsonDecode(response.body);
      if (missing is Map && missing['code'] == 'PGRST202') return null;
      throw const CafeRouteUnavailable();
    }
    if (response.statusCode != 200) throw const CafeRouteUnavailable();
    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic> ||
        body['ok'] != true ||
        body['found'] is! bool) {
      throw const CafeRouteUnavailable();
    }
    if (body['found'] == false) return null;
    final route = CafeRoute.fromJson(body, mainUrl: mainUrl, mainKey: mainKey);
    if (restaurantId != null && restaurantId != route.restaurantId) {
      throw const CafeRouteUnavailable();
    }
    return route;
  } on Object {
    throw const CafeRouteUnavailable();
  } finally {
    if (client == null) connection.close();
  }
}

/// Protects the old server's durable queue even when a device missed the entire move.
bool cafeRouteMayChange({
  required int pending,
  required int failed,
  required bool flushing,
}) => pending == 0 && failed == 0 && !flushing;

bool cafeRouteNeedsFreshSignIn(
  CafeRoute? previous,
  CafeRoute next,
  String configuredUrl,
) =>
    next.url != (previous?.url ?? configuredUrl) ||
    next.generation > (previous?.generation ?? 0);
