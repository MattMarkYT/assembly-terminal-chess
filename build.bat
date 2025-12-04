mkdir Debug
cd .\Debug
ml  /c /Zi /nologo /I . /I C:\Irvine ../TerminalChess.asm
ml  /c /Zi /nologo /I . /I C:\Irvine ../SmallHelpers.asm
ml  /c /Zi /nologo /I . /I C:\Irvine ../ChessHistory.asm
ml  /c /Zi /nologo /I . /I C:\Irvine ../ChessIO.asm
ml  /c /Zi /nologo /I . /I C:\Irvine ../Chessboard.asm
ml  /c /Zi /nologo /I . /I C:\Irvine ../ChessFeedback.asm
link /nologo /DEBUG /SUBSYSTEM:CONSOLE /ENTRY:main ^
 /LIBPATH:C:\Irvine ^
 /LIBPATH:"C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\um\x86" ^
 /LIBPATH:"C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\ucrt\x86" ^
 TerminalChess.obj SmallHelpers.obj ChessHistory.obj Chessboard.obj ChessIO.obj ChessFeedback.obj Irvine32.lib kernel32.lib user32.lib ^
 /OUT:Project.exe

cd ..