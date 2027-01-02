property t : "T14 Ventura"
on run
	set here to "/bin/bash " & quoted form of ((POSIX path of (path to me)) & "Contents/Resources/xe/pasang.sh")
	try
		set s to do shell script here & " state"
		if s is "lain" then
			display dialog "XeGfx versi lain sudah terpasang di Mac ini, jadi tidak ada yang diubah." buttons {"OK"} default button "OK" with title t
			return
		else if s is "kosong" or s is "lama" then
			set w to "Pasang akselerasi grafis (XeGfx) dan mic internal untuk T14?"
			if s is "lama" then set w to "Ganti dengan versi yang lebih baru?"
			display dialog w & return & return & "Butuh password, dan bisa beberapa menit tanpa tampilan apa pun. Jangan ditutup." buttons {"Batal", "Pasang"} default button "Pasang" cancel button "Batal" with title t
			my say_(my admin(here & " pasang"))
			return
		end if
		set {r, u} to {"Buat laporan", "Lepas semuanya"}
		set c to choose from list {r, u} with title t with prompt "XeGfx dan mic sudah terpasang." default items {r} OK button name "Lanjut" cancel button name "Tutup"
		if c is false then return
		if item 1 of c is u then
			my say_(my admin(here & " lepas"))
		else
			my admin(here & " report " & quoted form of ((POSIX path of (path to desktop folder)) & "laporan-xegfx.txt"))
			my say_("Selesai. File laporan-xegfx.txt ada di Desktop.")
		end if
	on error msg number n
		if n is not -128 then display alert t message msg as critical
	end try
end run
on admin(c)
	with timeout of 3600 seconds
		return do shell script c with administrator privileges
	end timeout
end admin
on say_(m)
	display dialog m buttons {"OK"} default button "OK" with title t
end say_
