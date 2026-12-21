extends RefCounted

func trigger_color(count: int) -> Color:
	return Color("ff9252") if count % 2 else Color("99eb65")
