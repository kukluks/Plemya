class_name ExactNumbers extends RefCounted
# Точная запись дробных чисел в сохранение.
# JSON в Godot теряет последние биты чисел, поэтому число кладётся его байтами
# как есть, а при загрузке собирается обратно бит в бит. Иначе загруженный
# мир чуть-чуть не равен сохранённому, и отпечаток мира не сходится.

static func encode(value: float) -> PackedByteArray:
	return var_to_bytes(value)

static func decode(value: Variant, fallback: float = 0.0) -> float:
	if value is PackedByteArray:
		return float(bytes_to_var(value))
	if value is Array:
		var packed := PackedByteArray()
		for byte in value:
			packed.append(int(byte))
		return _from_packed(packed, fallback)
	if value is String:
		var text := String(value)
		if text.begins_with("["):
			# JSON превратил байты в строку "[3, 0, ...]": читаем числа обратно.
			var packed := PackedByteArray()
			for part in text.trim_prefix("[").trim_suffix("]").split(","):
				var trimmed := part.strip_edges()
				if trimmed != "":
					packed.append(int(trimmed))
			return _from_packed(packed, fallback)
		return text.to_float()
	if value == null:
		return fallback
	return float(value)

static func _from_packed(packed: PackedByteArray, fallback: float) -> float:
	if packed.is_empty():
		return fallback
	var decoded: Variant = bytes_to_var(packed)
	return float(decoded) if decoded != null else fallback
