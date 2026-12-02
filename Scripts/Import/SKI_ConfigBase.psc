Scriptname SKI_ConfigBase extends Quest
{
    Compile-only stub of SkyUI's MCM base.
    Not installed. The game uses SkyUI's SKI_ConfigBase.pex.
}

int property TOP_TO_BOTTOM = 2 autoReadonly
string property ModName auto
string[] property Pages auto

event OnConfigInit()
endevent

event OnPageReset(string a_page)
endevent

event OnOptionHighlight(int a_option)
endevent

event OnOptionSelect(int a_option)
endevent

function SetInfoText(string a_text)
endfunction

function SetCursorFillMode(int a_fillMode)
endfunction

int function AddHeaderOption(string a_text, int a_flags = 0)
	return 0
endfunction

int function AddToggleOption(string a_text, bool a_checked, int a_flags = 0)
	return 0
endfunction

function SetToggleOptionValue(int a_option, bool a_checked, bool a_noUpdate = false)
endfunction
