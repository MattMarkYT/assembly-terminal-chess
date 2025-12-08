INCLUDE Irvine32.inc
INCLUDE ChessHistory.inc
INCLUDE Chessboard.inc

; TODO:
;	- Fix how Castles are saved
;	- Create a module for saving and loading ChessHistory
;	- Create a module that allows for replaying saved games

.data

	ChessMove struct
		moveCoords 			DWORD 0		; y2-x2-y1-x1
		movedPieceBefore 	BYTE 0		; Moved piece before move
		movedPieceAfter		BYTE 0		; Moved piece after move
		specialData 		BYTE 0		; Captured piece, Castled Rook original position, or 0
		gameStatus			BYTE 0		; A backup of gameStatus, also used to determine end type
	ChessMove ENDS

	moveHistory 	ChessMove 2048 DUP (<?,?,?,0,0>) 	; Save up to 2048 moves
	moveHistoryLen 	DWORD 0								; The length of the array
	FiftyMoveRule 	BYTE 0								; Keeps track of 50 move rule

.code

; Sets current ChessMove move coordinates
; Input: edx (move coordinates y2-x2-y1-x1)
SetMoveCoords PROC uses eax

	mov eax, moveHistoryLen			; Get length
	mov [moveHistory + eax].moveCoords, edx

	ret
SetMoveCoords ENDP

; Sets current ChessMove captured piece
; Input: edi (captured piece)
SetCapturedPiece PROC uses eax bx
	
	mov eax, moveHistoryLen			; Get length
	mov bl, [edi]					; Get captured piece
	mov [moveHistory + eax].specialData, bl

	ret
SetCapturedPiece ENDP

; Sets current ChessMove captured piece's en passanted flag (used when rewinding)
SetCaptureEnPassant PROC uses eax
	
	mov eax, moveHistoryLen						; Get length
	mov bl, [moveHistory + eax].specialData		; Get captured piece
	or bl, WAS_EN_PASSANTED						; Set WAS_EN_PASSANTED flag
	mov [moveHistory + eax].specialData, bl

	ret
SetCaptureEnPassant ENDP

; Sets current ChessMove captured piece
; Input: esi (moving piece)
SetMovedPieceBefore PROC uses eax bx

	mov eax, moveHistoryLen			; Get length
	mov bl, [esi]					; Get moved piece
	mov [moveHistory + eax].movedPieceBefore, bl

	ret
SetMovedPieceBefore ENDP

; Sets current ChessMove captured piece
; Input: edi (moved piece)
SetMovedPieceAfter PROC uses eax bx

	mov eax, moveHistoryLen			; Get length
	mov bl, [edi]					; Get moved piece
	mov [moveHistory + eax].movedPieceAfter, bl

	ret
SetMovedPieceAfter ENDP

SetEndingMove PROC

	mov eax, moveHistoryLen
	mov [moveHistory + eax].movedPieceAfter, bl

	ret
SetEndingMove ENDP

; Increments length to point to the next ChessMove
IncrementChessHistory PROC uses eax bx

	; First we'll do 50 move rule logic
	mov eax, moveHistoryLen							; Get length
	mov bl, [moveHistory + eax].movedPieceBefore	; Get moved piece
	mov bh, [moveHistory + eax].specialData			; Get moved piece

	; 1. If pawn moves
		and bl, 0Fh			; Isolate piece type
		cmp bl, PAWN
		je RESET_FIFTY_MOVE	; If piece is pawn, reset counter

	; 2. If capture
		cmp bh, 0
		je DONT_RESET_FIFTY_MOVE	; If no special data, not a capture

		cmp bh, CASTLE
		je DONT_RESET_FIFTY_MOVE	; If castle, not a capture

	RESET_FIFTY_MOVE:
	mov FiftyMoveRule, 0
	jmp INCREMENT_LENGTH

	DONT_RESET_FIFTY_MOVE:
	mov al, FiftyMoveRule
	inc al
	mov FiftyMoveRule, al

	INCREMENT_LENGTH:
	; Then increment length
	mov eax, moveHistoryLen			; Get length
	add eax, SIZEOF ChessMove		; increment length by struct size
	mov	moveHistoryLen, eax
	
	ret
IncrementChessHistory ENDP

; Resets length to 0, clearing history
ResetChessHistory PROC

	mov	moveHistoryLen, 0
	mov FiftyMoveRule, 0
	ret
ResetChessHistory ENDP

; Get the current value of length
; Output: eax (length)
GetChessHistoryLength PROC

	mov eax, moveHistoryLen
	ret
GetChessHistoryLength ENDP

; Checks history to see if threefold repetition happened
; Output: Zero flag (1 if true, 0 if false)
CheckThreefoldRepetition PROC uses eax ebx cx esi edi

	mov eax, moveHistoryLen			; length
	mov ebx, SIZEOF ChessMove
	shl ebx, 3						; 2^3 = 8
	add ebx, SIZEOF ChessMove		; 8 + 1 = 9

	cmp eax, ebx					; cmp length, 9
	jl SKIP							; if (length < 9), not threefold repetition

	; Loop to check repetition
	mov esi, OFFSET moveHistory
	sub esi, SIZEOF ChessMove		; esi = moveArray.get(len-1)
	mov edi, esi

	mov ebx, SIZEOF ChessMove
	shl ebx, 2						; 2^2 = 4
	sub edi, ebx					; moveArray.get(len-1-4)

	mov cl, 4
	START_CHECK:
		; Get Moves
		mov eax, (ChessMove PTR [esi]).moveCoords	; current
		mov ebx, (ChessMove PTR [edi]).moveCoords	; current - 4

		cmp eax, ebx
		jne SKIP					; If moves aren't equal, not repetition

		; Move pointers back one previous move
		sub esi, SIZEOF ChessMove
		sub edi, SIZEOF ChessMove
		dec cl
	jnz START_CHECK

	test eax, 0 		; Set zero flag

	SKIP:
	ret
CheckThreefoldRepetition ENDP

; Checks if the fifty move rule is hit
; Output: Zero flag (1 if true, 0 if false)
CheckFiftyMoveRule PROC uses ax

	mov al, FiftyMoveRule
	cmp al, 100
	jge IS_FIFTY_MOVE			; if (FiftyMoveRule >= 100), true [Just in case counter somehow surpasses 100]
	jmp IS_NOT_FIFTY_MOVE		; else false

	IS_FIFTY_MOVE:
	test al, 0
	IS_NOT_FIFTY_MOVE:
	ret
CheckFiftyMoveRule ENDP

END