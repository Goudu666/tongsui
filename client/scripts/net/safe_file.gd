extends RefCounted
## 写会话、找回码、设备号：先写到旁边一份，写完了再换上去。手机随时会把后台的程序杀掉，
## 直接往原文件里写，写到一半被杀就剩半截，下回打开连自己是谁都读不出来。


static func store(path: String, text: String) -> bool:
	var tmp := path + ".new"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(text)
	f.close()
	if not ok:
		DirAccess.remove_absolute(tmp)  # 多半是手机满了：原来那份还在
		return false
	return DirAccess.rename_absolute(tmp, path) == OK


static func save(cf: ConfigFile, path: String) -> bool:
	return store(path, cf.encode_to_text())
