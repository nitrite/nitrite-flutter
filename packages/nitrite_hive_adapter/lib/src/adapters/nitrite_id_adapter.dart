import 'package:hive_ce/hive_ce.dart';
import 'package:nitrite/nitrite.dart';

/// @nodoc
class NitriteIdAdapter extends TypeAdapter<NitriteId> {
  @override
  int get typeId => 1;

  @override
  NitriteId read(BinaryReader reader) {
    return NitriteId.createId(reader.readString());
  }

  @override
  void write(BinaryWriter writer, NitriteId obj) {
    writer.writeString(obj.idValue);
  }
}
