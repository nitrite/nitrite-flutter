import 'package:hive_ce/hive_ce.dart';
import 'package:nitrite/nitrite.dart';

/// @nodoc
class FieldsAdapter extends TypeAdapter<Fields> {
  @override
  int get typeId => 6;

  @override
  Fields read(BinaryReader reader) {
    var fields = reader.readStringList();
    return Fields.withNames(fields);
  }

  @override
  void write(BinaryWriter writer, Fields obj) {
    writer.writeStringList(obj.fieldNames);
  }
}
