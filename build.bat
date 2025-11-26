mkdir Debug
cd .\Debug
"C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\14.44.35207\bin\Hostx86\x86\ml"  /c /Zi /nologo /I . /I C:\Irvine ../TerminalChess.asm
"C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\14.44.35207\bin\Hostx86\x86\ml"  /c /Zi /nologo /I . /I C:\Irvine ../SmallHelpers.asm
"C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\14.44.35207\bin\Hostx86\x86\ml"  /c /Zi /nologo /I . /I C:\Irvine ../ChessHistory.asm
"C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\14.44.35207\bin\Hostx86\x86\ml"  /c /Zi /nologo /I . /I C:\Irvine ../ChessIO.asm
"C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\14.44.35207\bin\Hostx86\x86\ml"  /c /Zi /nologo /I . /I C:\Irvine ../Chessboard.asm
"C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\14.44.35207\bin\Hostx86\x86\ml"  /c /Zi /nologo /I . /I C:\Irvine ../ChessFeedback.asm
"C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\14.44.35207\bin\Hostx86\x86\link" /nologo /DEBUG /SUBSYSTEM:CONSOLE /ENTRY:main ^
 /LIBPATH:C:\Irvine ^
 /LIBPATH:"C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\um\x86" ^
 /LIBPATH:"C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\ucrt\x86" ^
 TerminalChess.obj SmallHelpers.obj ChessHistory.obj Chessboard.obj ChessIO.obj ChessFeedback.obj Irvine32.lib kernel32.lib user32.lib ^
 /OUT:Project.exe

cd ..