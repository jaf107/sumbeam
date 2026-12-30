import 'package:sumbeam_reader/src/names.dart';
import 'package:test/test.dart';

void main() {
  test('a shop loses the city, country, phone number and web address after its name', () {
    const names = {
      'SAMPLE COLLECTION DHAKA BD': 'SAMPLE COLLECTION',
      'corner grocer MAKKA': 'corner grocer',
      'SAMPLE ROLLS JEDDA': 'SAMPLE ROLLS',
      'Sample Family Restaurant1DHAKA': 'Sample Family Restaurant1',
      'SOFTWARE* SAMPLE SUB +1415': 'SOFTWARE* SAMPLE SUB',
      'STREAM *SamplePremium g.co/': 'STREAM *SamplePremium',
      'SAMPLE RIDE HELP.RIDE.EXAMPLE': 'SAMPLE RIDE',
      'SAMPLE HOSTING 800-555-0100 US': 'SAMPLE HOSTING',
      'SAMPLE UNIVERSITY ******1111 US': 'SAMPLE UNIVERSITY',
      "SAMPLE HOTEL Cox's Bazar": 'SAMPLE HOTEL',
      'SAMPLE SWEETS TANGAIL': 'SAMPLE SWEETS',
      'SAMPLE PHARMA Moulvibazar BD': 'SAMPLE PHARMA',
      'SAMPLE LTDDhaka': 'SAMPLE LTD',
      'SAMPLE FOODS LIMITEDChattogram': 'SAMPLE FOODS LIMITED',
    };
    for (final MapEntry(key: written, value: name) in names.entries) {
      expect(shopName(written), name);
    }
  });

  test('a name that only looks like it ends in a place stays whole', () {
    for (final name in [
      'University of Dhaka',
      'SHOP.EXAMPLE',
      'Dhaka',
      'SAMPLE FOOD CO',
      'Route 66',
      'Taste of London',
      'SAMPLE CAFE 24',
      'Feni', // the district is the whole name
      'SAMPLE FARID', // a district cut short is a person's name
      'SAMPLE Dhaka Kitchen', // the city isn't at the end
    ]) {
      expect(shopName(name), name);
    }
  });

  test('a bank is called what it calls itself', () {
    const names = {
      'Sample Bank': 'Sample Bank',
      'Sample Bank PLC.': 'Sample Bank',
      'Sample Bank Apps Notification': 'Sample Bank',
      'SAMPLE Bank Mobile': 'SAMPLE Bank',
      'The Sample Bank Limited Alerts': 'The Sample Bank',
      'Bank Sample Limited': 'Bank Sample',
      'Bank of Samples': 'Bank of Samples',
      'SamplePay': 'SamplePay',
      'No-Reply': '',
      'Bank': '',
      'alerts@bank-a.example': '',
    };
    for (final MapEntry(key: written, value: name) in names.entries) {
      expect(bankName(written), name);
    }
  });
}
