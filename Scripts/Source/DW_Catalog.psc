Scriptname DW_Catalog extends Quest
{Name, hair, brow, and eye catalogs. Data only.}

string[] Function FemaleNames()
	return NordFemaleNames()
EndFunction

string[] Function MaleNames()
	return NordMaleNames()
EndFunction

string[] Function FirstNames(Race body, bool woman)
	; Names stay Nord while every body is Nord.
	if woman
		return NordFemaleNames()
	endif
	return NordMaleNames()
EndFunction

string[] Function NordFemaleNames()
	string[] names = new string[40]
	names[0] = "Hrolda"
	names[1] = "Brynja"
	names[2] = "Signe"
	names[3] = "Ragnhild"
	names[4] = "Vigdis"
	names[5] = "Thora"
	names[6] = "Alfhild"
	names[7] = "Ylva"
	names[8] = "Torunn"
	names[9] = "Svanhild"
	names[10] = "Ingifr"
	names[11] = "Disa"
	names[12] = "Katla"
	names[13] = "Liv"
	names[14] = "Eirika"
	names[15] = "Helga"
	names[16] = "Runa"
	names[17] = "Freja"
	names[18] = "Sigrid"
	names[19] = "Revna"
	names[20] = "Bodil"
	names[21] = "Gunnhild"
	names[22] = "Thyra"
	names[23] = "Solveig"
	names[24] = "Hrefna"
	names[25] = "Ashild"
	names[26] = "Eydis"
	names[27] = "Haldis"
	names[28] = "Jorunn"
	names[29] = "Magnhild"
	names[30] = "Sigrun"
	names[31] = "Tove"
	names[32] = "Unn"
	names[33] = "Valdis"
	names[34] = "Yrsa"
	names[35] = "Dagny"
	names[36] = "Hildr"
	names[37] = "Idunn"
	names[38] = "Kelda"
	names[39] = "Nessa"
	return names
EndFunction

string[] Function NordMaleNames()
	string[] names = new string[40]
	names[0] = "Krag"
	names[1] = "Torvik"
	names[2] = "Hrogar"
	names[3] = "Brogar"
	names[4] = "Halvar"
	names[5] = "Jorund"
	names[6] = "Skuli"
	names[7] = "Vidar"
	names[8] = "Hakon"
	names[9] = "Ivar"
	names[10] = "Njall"
	names[11] = "Leif"
	names[12] = "Arne"
	names[13] = "Calder"
	names[14] = "Stenvar"
	names[15] = "Ulf"
	names[16] = "Bram"
	names[17] = "Einar"
	names[18] = "Frode"
	names[19] = "Gunnar"
	names[20] = "Harald"
	names[21] = "Ingmar"
	names[22] = "Knut"
	names[23] = "Magnus"
	names[24] = "Orm"
	names[25] = "Ragnar"
	names[26] = "Sigurd"
	names[27] = "Stig"
	names[28] = "Torsten"
	names[29] = "Viggo"
	names[30] = "Yngvar"
	names[31] = "Haldor"
	names[32] = "Kjell"
	names[33] = "Marden"
	names[34] = "Rurik"
	names[35] = "Torbjorn"
	names[36] = "Valtar"
	names[37] = "Korvir"
	names[38] = "Logar"
	names[39] = "Sten"
	return names
EndFunction

string[] Function ImperialFemaleNames()
	string[] names = new string[30]
	names[0] = "Adrianne"
	names[1] = "Octavia"
	names[2] = "Lucia"
	names[3] = "Flavia"
	names[4] = "Camilla"
	names[5] = "Vittoria"
	names[6] = "Faida"
	names[7] = "Hilde"
	names[8] = "Aquila"
	names[9] = "Julia"
	names[10] = "Marcella"
	names[11] = "Portia"
	names[12] = "Sibylla"
	names[13] = "Cassia"
	names[14] = "Livia"
	names[15] = "Minerva"
	names[16] = "Valeria"
	names[17] = "Antonia"
	names[18] = "Drusilla"
	names[19] = "Fabiola"
	names[20] = "Honoria"
	names[21] = "Junia"
	names[22] = "Lucilla"
	names[23] = "Marcia"
	names[24] = "Priscilla"
	names[25] = "Rufina"
	names[26] = "Severa"
	names[27] = "Tullia"
	names[28] = "Verina"
	names[29] = "Vipsania"
	return names
EndFunction

string[] Function ImperialMaleNames()
	string[] names = new string[30]
	names[0] = "Marius"
	names[1] = "Caius"
	names[2] = "Decimus"
	names[3] = "Tullius"
	names[4] = "Vitellus"
	names[5] = "Cicero"
	names[6] = "Hadrian"
	names[7] = "Quintus"
	names[8] = "Cassius"
	names[9] = "Octavian"
	names[10] = "Severan"
	names[11] = "Titus"
	names[12] = "Lucan"
	names[13] = "Flavius"
	names[14] = "Marcellus"
	names[15] = "Varro"
	names[16] = "Drusus"
	names[17] = "Festus"
	names[18] = "Galeno"
	names[19] = "Hadvan"
	names[20] = "Italo"
	names[21] = "Juvenal"
	names[22] = "Lentulus"
	names[23] = "Maximus"
	names[24] = "Nerian"
	names[25] = "Priscus"
	names[26] = "Regulus"
	names[27] = "Silvanus"
	names[28] = "Torvar"
	names[29] = "Valerian"
	return names
EndFunction

string[] Function BretonFemaleNames()
	string[] names = new string[30]
	names[0] = "Sybille"
	names[1] = "Vivienne"
	names[2] = "Elspeth"
	names[3] = "Rosaline"
	names[4] = "Yrthene"
	names[5] = "Nilsine"
	names[6] = "Betrid"
	names[7] = "Lisbet"
	names[8] = "Muiri"
	names[9] = "Ileana"
	names[10] = "Beatrice"
	names[11] = "Celandine"
	names[12] = "Danaris"
	names[13] = "Elowyn"
	names[14] = "Fabienne"
	names[15] = "Gisele"
	names[16] = "Henriette"
	names[17] = "Imerane"
	names[18] = "Jehanne"
	names[19] = "Kaeliane"
	names[20] = "Lucien"
	names[21] = "Marielle"
	names[22] = "Nerine"
	names[23] = "Odette"
	names[24] = "Perrine"
	names[25] = "Reynaude"
	names[26] = "Severine"
	names[27] = "Thiressa"
	names[28] = "Ursinne"
	names[29] = "Valerian"
	return names
EndFunction

string[] Function BretonMaleNames()
	string[] names = new string[30]
	names[0] = "Reynaud"
	names[1] = "Perrin"
	names[2] = "Garan"
	names[3] = "Degaine"
	names[4] = "Rohaine"
	names[5] = "Imedhnain"
	names[6] = "Thonar"
	names[7] = "Rolff"
	names[8] = "Enric"
	names[9] = "Bertrand"
	names[10] = "Calcelmo"
	names[11] = "Daynan"
	names[12] = "Edwyr"
	names[13] = "Faustin"
	names[14] = "Girald"
	names[15] = "Hamal"
	names[16] = "Ildric"
	names[17] = "Jaufre"
	names[18] = "Keneric"
	names[19] = "Lucan"
	names[20] = "Mirabelle"
	names[21] = "Nurien"
	names[22] = "Ocheeva"
	names[23] = "Pelin"
	names[24] = "Quentyr"
	names[25] = "Rourken"
	names[26] = "Sevan"
	names[27] = "Thierry"
	names[28] = "Uthger"
	names[29] = "Varon"
	return names
EndFunction

string[] Function RedguardFemaleNames()
	string[] names = new string[30]
	names[0] = "Saadia"
	names[1] = "Iman"
	names[2] = "Rayya"
	names[3] = "Suvaris"
	names[4] = "Aicantar"
	names[5] = "Nadiya"
	names[6] = "Laleh"
	names[7] = "Zahra"
	names[8] = "Jameela"
	names[9] = "Farida"
	names[10] = "Khayla"
	names[11] = "Amira"
	names[12] = "Basima"
	names[13] = "Dalia"
	names[14] = "Esha"
	names[15] = "Fatima"
	names[16] = "Ghadah"
	names[17] = "Hadiya"
	names[18] = "Inaya"
	names[19] = "Jazira"
	names[20] = "Kamila"
	names[21] = "Layla"
	names[22] = "Mahira"
	names[23] = "Naila"
	names[24] = "Omera"
	names[25] = "Qadira"
	names[26] = "Rania"
	names[27] = "Shazia"
	names[28] = "Tahira"
	names[29] = "Yasmin"
	return names
EndFunction

string[] Function RedguardMaleNames()
	string[] names = new string[30]
	names[0] = "Nazir"
	names[1] = "Kematu"
	names[2] = "Hakim"
	names[3] = "Rashid"
	names[4] = "Omar"
	names[5] = "Yusuf"
	names[6] = "Sayid"
	names[7] = "Farouk"
	names[8] = "Bashir"
	names[9] = "Cyrus"
	names[10] = "Darim"
	names[11] = "Eman"
	names[12] = "Fahim"
	names[13] = "Gamal"
	names[14] = "Hazim"
	names[15] = "Ihab"
	names[16] = "Jabir"
	names[17] = "Karim"
	names[18] = "Latif"
	names[19] = "Munir"
	names[20] = "Nadim"
	names[21] = "Osric"
	names[22] = "Qadir"
	names[23] = "Rafiq"
	names[24] = "Saeed"
	names[25] = "Tariq"
	names[26] = "Umair"
	names[27] = "Walid"
	names[28] = "Xavi"
	names[29] = "Zahir"
	return names
EndFunction

string[] Function Epithets()
	string[] names = new string[24]
	names[0] = "the Bloodied"
	names[1] = "the Flayer"
	names[2] = "the Swift"
	names[3] = "the Warded"
	names[4] = "the Hunter"
	names[5] = "the Brute"
	names[6] = "the Pale"
	names[7] = "the Red"
	names[8] = "the Thorn"
	names[9] = "the Ashen"
	names[10] = "the Grinning"
	names[11] = "the Iron"
	names[12] = "the Keen"
	names[13] = "the Bold"
	names[14] = "the Silent"
	names[15] = "the Cruel"
	names[16] = "the Stone"
	names[17] = "the Wolf"
	names[18] = "the Storm"
	names[19] = "the Shield"
	names[20] = "the Hollow"
	names[21] = "the Burning"
	names[22] = "the Cunning"
	names[23] = "the Unbroken"
	return names
EndFunction

int[] Function EpithetTraits()
	int[] traits = new int[24]
	int i = 0
	while i < 12
		traits[i] = i
		i += 1
	endwhile
	traits[12] = 4
	traits[13] = 5
	traits[14] = 6
	traits[15] = 1
	traits[16] = 11
	traits[17] = 4
	traits[18] = 2
	traits[19] = 3
	traits[20] = 9
	traits[21] = 7
	traits[22] = 10
	traits[23] = 0
	return traits
EndFunction

int[] Function FemaleBrows()
	int[] ids = new int[11]
	ids[0] = 0x00000A30
	ids[1] = 0x00000A31
	ids[2] = 0x00000A32
	ids[3] = 0x00000A33
	ids[4] = 0x00000A34
	ids[5] = 0x00000A35
	ids[6] = 0x00000A36
	ids[7] = 0x00000A37
	ids[8] = 0x00000A38
	ids[9] = 0x00000A39
	ids[10] = 0x00000A3A
	return ids
EndFunction

int[] Function MaleBrows()
	int[] ids = new int[11]
	ids[0] = 0x00000931
	ids[1] = 0x00000932
	ids[2] = 0x00000933
	ids[3] = 0x00000934
	ids[4] = 0x00000935
	ids[5] = 0x00000936
	ids[6] = 0x00000937
	ids[7] = 0x00000938
	ids[8] = 0x00000939
	ids[9] = 0x0000093A
	ids[10] = 0x0000093B
	return ids
EndFunction

int[] Function OrcBrows()
	int[] ids = new int[5]
	ids[0] = 0x00000941
	ids[1] = 0x00000942
	ids[2] = 0x00000943
	ids[3] = 0x00000944
	ids[4] = 0x00000945
	return ids
EndFunction

int[] Function Beards()
	int[] ids = new int[12]
	ids[0] = 0x00000901
	ids[1] = 0x00000903
	ids[2] = 0x00000906
	ids[3] = 0x00000909
	ids[4] = 0x0000090C
	ids[5] = 0x0000090F
	ids[6] = 0x00000912
	ids[7] = 0x00000915
	ids[8] = 0x00000918
	ids[9] = 0x0000091B
	ids[10] = 0x0000091E
	ids[11] = 0x00000922
	return ids
EndFunction

int[] Function FemaleHumanEyes()
	int[] ids = new int[12]
	ids[0] = 0x0000B03C
	ids[1] = 0x0000B03D
	ids[2] = 0x0000B038
	ids[3] = 0x0000B050
	ids[4] = 0x0000B051
	ids[5] = 0x0000B052
	ids[6] = 0x000012CD
	ids[7] = 0x000012CE
	ids[8] = 0x000012D0
	ids[9] = 0x0000438B
	ids[10] = 0x0000183A
	ids[11] = 0x000012D3
	return ids
EndFunction

int[] Function MaleHumanEyes()
	int[] ids = new int[12]
	ids[0] = 0x0000B5C9
	ids[1] = 0x0000B5C8
	ids[2] = 0x0000B5CA
	ids[3] = 0x0000B5CC
	ids[4] = 0x0000B5CD
	ids[5] = 0x0000B5CE
	ids[6] = 0x00002DCA
	ids[7] = 0x00002DCC
	ids[8] = 0x00002DCE
	ids[9] = 0x0000B5CF
	ids[10] = 0x0000B5D0
	ids[11] = 0x0000B5D1
	return ids
EndFunction

int[] Function FemaleElfEyes()
	int[] ids = new int[10]
	ids[0] = 0x00005ECE
	ids[1] = 0x00004E68
	ids[2] = 0x00004E6F
	ids[3] = 0x00004E71
	ids[4] = 0x00004E70
	ids[5] = 0x00004E69
	ids[6] = 0x00004E72
	ids[7] = 0x00004E6D
	ids[8] = 0x00004E6E
	ids[9] = 0x00004E6C
	return ids
EndFunction

int[] Function MaleElfEyes()
	int[] ids = new int[8]
	ids[0] = 0x00005EE3
	ids[1] = 0x00005ED2
	ids[2] = 0x00005ED3
	ids[3] = 0x00005ED1
	ids[4] = 0x00005EDF
	ids[5] = 0x00005EDE
	ids[6] = 0x00005EDC
	ids[7] = 0x00005EDD
	return ids
EndFunction

int[] Function FemaleOrcEyes()
	int[] ids = new int[4]
	ids[0] = 0x00007487
	ids[1] = 0x00007489
	ids[2] = 0x00006F20
	ids[3] = 0x00007488
	return ids
EndFunction

int[] Function MaleOrcEyes()
	int[] ids = new int[4]
	ids[0] = 0x0000748A
	ids[1] = 0x0000748C
	ids[2] = 0x00006F21
	ids[3] = 0x0000748B
	return ids
EndFunction

int[] Function KsFemaleHairs()
	int[] ids = new int[30]
	ids[0] = 0x00016203
	ids[1] = 0x0002D725
	ids[2] = 0x0002D71D
	ids[3] = 0x00000D62
	ids[4] = 0x00000D64
	ids[5] = 0x00000D66
	ids[6] = 0x00000D68
	ids[7] = 0x00000D6A
	ids[8] = 0x00000D6E
	ids[9] = 0x00000D70
	ids[10] = 0x00000D72
	ids[11] = 0x000012D6
	ids[12] = 0x000012D8
	ids[13] = 0x000012DA
	ids[14] = 0x000012DC
	ids[15] = 0x000012DE
	ids[16] = 0x00001842
	ids[17] = 0x00001844
	ids[18] = 0x00002872
	ids[19] = 0x00002874
	ids[20] = 0x00002876
	ids[21] = 0x00002878
	ids[22] = 0x0000287A
	ids[23] = 0x0000287C
	ids[24] = 0x0000287E
	ids[25] = 0x00002880
	ids[26] = 0x00002882
	ids[27] = 0x00002DE6
	ids[28] = 0x0000334A
	ids[29] = 0x00003E12
	return ids
EndFunction

int[] Function KsMaleHairs()
	int[] ids = new int[20]
	ids[0] = 0x000ADC57
	ids[1] = 0x0000230C
	ids[2] = 0x0000230E
	ids[3] = 0x00006ECA
	ids[4] = 0x00007438
	ids[5] = 0x0000743B
	ids[6] = 0x0000799F
	ids[7] = 0x00009491
	ids[8] = 0x00009493
	ids[9] = 0x0000AA29
	ids[10] = 0x0000CA99
	ids[11] = 0x0000CFFD
	ids[12] = 0x0000DAC5
	ids[13] = 0x0000DAC7
	ids[14] = 0x0000F062
	ids[15] = 0x0000F075
	ids[16] = 0x0000F077
	ids[17] = 0x0000F079
	ids[18] = 0x000100B0
	ids[19] = 0x000100B2
	return ids
EndFunction

int[] Function ApachiiFemaleHairs()
	; Human styles only. Elf and Orc-only Apachii entries are skipped so a
	; Nord-templated face keeps a matching hair.
	int[] ids = new int[16]
	ids[0] = 0x00001DA7
	ids[1] = 0x00001DA8
	ids[2] = 0x00001DAA
	ids[3] = 0x00000D65
	ids[4] = 0x0000230F
	ids[5] = 0x00000D62
	ids[6] = 0x000012C9
	ids[7] = 0x000038A6
	ids[8] = 0x000012CB
	ids[9] = 0x000012CD
	ids[10] = 0x000012CF
	ids[11] = 0x00001836
	ids[12] = 0x00001837
	ids[13] = 0x00001838
	ids[14] = 0x0000693A
	ids[15] = 0x00006EA7
	return ids
EndFunction

int[] Function ApachiiMaleHairs()
	int[] ids = new int[11]
	ids[0] = 0x00002317
	ids[1] = 0x00002318
	ids[2] = 0x00002319
	ids[3] = 0x00003E17
	ids[4] = 0x00003E18
	ids[5] = 0x00003E19
	ids[6] = 0x00003E1A
	ids[7] = 0x00003E1B
	ids[8] = 0x00003E1C
	ids[9] = 0x00003E1D
	ids[10] = 0x00007EDD
	return ids
EndFunction

; ---------------------------------------------------------------------------
; Vanilla Skyrim.esm head-part tables used by MatchHeadToRace. Only Nord
; face ids are known-good (lifted from the pool templates in RestoreVanillaHead
; above). The other races return 0 for Face, which MatchHeadToRace reads as
; "leave the current face alone" and treats as a soft fallback. Eyes, brows,
; and beards share the vanilla "Human*" head parts and work for all four
; human races without swapping the face mesh.
; ---------------------------------------------------------------------------

int Function VanillaFaceId(Race body, bool woman)
	if !body
		if woman
			return 0x000EC1B2
		endif
		return 0x0008555F
	endif
	int id = Math.LogicalAnd(body.GetFormID(), 0x00FFFFFF)
	if id == 0x00013746 ; Nord
		if woman
			return 0x000EC1B2
		endif
		return 0x0008555F
	endif
	; Imperial, Breton, Redguard faces are left to the templated base. The
	; HPH path in DW_Head.ApplyModFace handles a race-specific face when the
	; mod is installed.
	return 0
EndFunction

int[] Function VanillaHumanEyesFemale()
	int[] ids = new int[6]
	ids[0] = 0x00051146 ; FemaleEyesHumanBlue (verified)
	ids[1] = 0x000B5C87 ; FemaleEyesHumanBrown
	ids[2] = 0x000B5C88 ; FemaleEyesHumanGreen
	ids[3] = 0x000B5C89 ; FemaleEyesHumanHazel
	ids[4] = 0x000B5C86 ; FemaleEyesHumanGrey
	ids[5] = 0x000B5C8A ; FemaleEyesHumanDarkBrown
	return ids
EndFunction

int[] Function VanillaHumanEyesMale()
	int[] ids = new int[6]
	ids[0] = 0x00051405 ; MaleEyesHumanBlue (verified)
	ids[1] = 0x000B5C8B ; MaleEyesHumanBrown
	ids[2] = 0x000B5C8C ; MaleEyesHumanGreen
	ids[3] = 0x000B5C8D ; MaleEyesHumanHazel
	ids[4] = 0x000B5C8E ; MaleEyesHumanGrey
	ids[5] = 0x000B5C8F ; MaleEyesHumanDarkBrown
	return ids
EndFunction

int[] Function VanillaHumanBrowsFemale()
	int[] ids = new int[3]
	ids[0] = 0x0007291A ; FemaleBrowsHumanShortArch (verified)
	ids[1] = 0x000EC1B3
	ids[2] = 0x000EC1B4
	return ids
EndFunction

int[] Function VanillaHumanBrowsMale()
	int[] ids = new int[3]
	ids[0] = 0x000CDD71 ; MaleBrowsHumanArch (verified)
	ids[1] = 0x000CDD72
	ids[2] = 0x000CDD73
	return ids
EndFunction

int[] Function VanillaBeards()
	int[] ids = new int[4]
	ids[0] = 0x000C716E ; MaleBeardLong01 (verified)
	ids[1] = 0x000C716F
	ids[2] = 0x000C7170
	ids[3] = 0x000C7171
	return ids
EndFunction
