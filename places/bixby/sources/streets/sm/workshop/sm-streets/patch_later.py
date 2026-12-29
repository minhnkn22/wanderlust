import sys
p=sys.argv[1];t=open(p).read()
t=t.replace("			var code := int(_courier.code(row.id))\n","			var t0 := Time.get_ticks_usec()\n			var code := int(_courier.code(row.id))\n",1)
t=t.replace("				_over(path, row)\n				_answer(path, row, HTTPRequest.RESULT_SUCCESS if code","				var t1 := Time.get_ticks_usec()\n				_over(path, row)\n				_answer(path, row, HTTPRequest.RESULT_SUCCESS if code",1)
t=t.replace("HTTPRequest.RESULT_CANT_CONNECT, code, bytes)\n				continue","HTTPRequest.RESULT_CANT_CONNECT, code, bytes)\n				if path.ends_with('.pck'): print('PARCEL %s take %.0f answer %.0f %s' % [path.get_file(), (t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0, str(marks)])\n				marks = []\n				continue",1)
t=t.replace("var _wait := {}","var marks := []\nvar _wait := {}",1)
t=t.replace("		if not fine or not ProjectSettings","		marks.append(Time.get_ticks_msec())\n		if not fine or not ProjectSettings",1)
t=t.replace("		_packs.get_or_add","		marks.append(Time.get_ticks_msec())\n		_packs.get_or_add",1)
open(p,"w").write(t)
