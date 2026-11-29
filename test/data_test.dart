// The data must be byte-identical to DrawnUi.ListBench's (.NET Random(42)); values printed by the .NET generator.
import 'package:flutter_test/flutter_test.dart';
import 'package:listbench_flutter/data.dart';

void main() {
  test('same data as the .NET bench', () {
    final json = buildJson(itemCount);
    expect(json.length, 1804767);
    expect(json, startsWith('[{"id":0,"name":"Jack Harrison","email":"jack.harrison0@initech.dev","department":"Engineering",'
        '"score":38,"registered_at":"2023-01-28","tags":["lead","mobile"],"is_active":false},'));
    expect(json, endsWith('{"id":9999,"name":"Lucas Coleman","email":"lucas.coleman8@northwind.co","department":"Marketing",'
        '"score":54,"registered_at":"2022-10-09","tags":["contract","data"],"is_active":true}]'));
    final r = runPhases(json);
    expect(r.items.length, itemCount);
    expect(r.items.first.score >= r.items.last.score, isTrue);
  });
}
