/// آخر تعديل يكسب، ولو الوقت متساوي يكسب الجهاز الأكبر معرفاً
bool shouldApply({
  required int? localTs,
  required String? localDevice,
  required int incomingTs,
  required String incomingDevice,
}) {
  if (localTs == null || localDevice == null) return true;
  if (incomingTs != localTs) return incomingTs > localTs;
  return incomingDevice.compareTo(localDevice) > 0;
}
