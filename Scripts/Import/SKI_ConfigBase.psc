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

event OnConfigOpen()
endevent

event OnConfigClose()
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

function SetCursorPosition(int a_position)
endfunction

int function AddHeaderOption(string a_text, int a_flags = 0)
	return 0
endfunction

int function AddToggleOption(string a_text, bool a_checked, int a_flags = 0)
	return 0
endfunction

function SetToggleOptionValue(int a_option, bool a_checked, bool a_noUpdate = false)
endfunction

int function AddTextOption(string a_text, string a_value, int a_flags = 0)
	return 0
endfunction

function SetTextOptionValue(int a_option, string a_value, bool a_noUpdate = false)
endfunction

int function AddInputOption(string a_text, string a_value, int a_flags = 0)
	return 0
endfunction

function SetInputDialogStartText(string a_text)
endfunction

int function AddSliderOption(string a_text, float a_value, string a_formatString = "{0}", int a_flags = 0)
	return 0
endfunction

function SetSliderOptionValue(int a_option, float a_value, string a_formatString = "{0}", bool a_noUpdate = false)
endfunction

function SetSliderDialogStartValue(float a_value)
endfunction

function SetSliderDialogDefaultValue(float a_value)
endfunction

function SetSliderDialogRange(float a_min, float a_max)
endfunction

function SetSliderDialogInterval(float a_interval)
endfunction

function ForcePageReset()
endfunction
