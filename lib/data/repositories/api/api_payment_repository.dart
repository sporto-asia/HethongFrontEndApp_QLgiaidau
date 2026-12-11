import 'package:app_quanly_giaidau/core/services/app_logger.dart';
import 'package:app_quanly_giaidau/core/services/dio_client.dart';
import 'package:app_quanly_giaidau/core/utils/json_parser.dart';
import 'package:app_quanly_giaidau/data/models/payment_model.dart';

class PaymentRepository {
  static const _log = AppLogger('PaymentRepo');
  final DioClient _dioClient;

  PaymentRepository(this._dioClient);

  Future<List<PaymentModel>> getMyPayments() async {
    try {
      final response = await _dioClient.dio.get('/payments/me');
      if (response.statusCode == 200) {
        final list = JsonParser.parseMap(response.data)?['data'];
        if (list is! List) return [];
        return list
            .whereType<Map<String, dynamic>>()
            .map(PaymentModel.fromJson)
            .toList();
      }
      return [];
    } catch (e, stack) {
      _log.error('Error fetching payments', e, stack);
      rethrow;
    }
  }

  Future<PaymentModel?> getPaymentById(String id) async {
    try {
      final response = await _dioClient.dio.get('/payments/$id');
      if (response.statusCode == 200) {
        final data = JsonParser.parseMap(
          JsonParser.parseMap(response.data)?['data'],
        );
        if (data != null) return PaymentModel.fromJson(data);
      }
      return null;
    } catch (e, stack) {
      _log.error('Error fetching payment $id', e, stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> createPaymentLink(CreatePaymentDto dto) async {
    try {
      final response = await _dioClient.dio.post(
        '/payments/create-link',
        data: dto.toJson(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return JsonParser.parseMap(
          JsonParser.parseMap(response.data)?['data'],
        );
      }
      return null;
    } catch (e, stack) {
      _log.error('Error creating payment link', e, stack);
      rethrow;
    }
  }
}
