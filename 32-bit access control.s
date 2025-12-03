        AREA    ThirtyTwoBitAccessControl, CODE, READONLY
        EXPORT  main
        ENTRY

; -------------------------------------------------------------
; main: entry point
; - check credentials (reads InputID/InputPW from memory)
; - call 3 demo feature functions (each validates access_level)
; - infinite stop loop
; -------------------------------------------------------------

main
        BL      check_credentials      ; sets access_level in memory (0/1/2)
        ;BL      feature1               ; Editable by everyone
        BL      feature2               ; Editable by junior+senior (access_level >= 1)
        BL      feature3               ; Editable by senior only (access_level == 2)

stop
        B       stop

; -------------------------------------------------------------
; check_credentials
; - reads InputID and InputPW from memory
; - stores InputID into user_id_log (as requested)
; - searches SeniorIDs and JuniorIDs arrays (5 entries each)
; - when ID matches, checks corresponding password
; - sets access_level = 2 (senior) or 1 (junior) only if password matches
; - if no match or wrong password: access_level remains 0
; -------------------------------------------------------------
check_credentials
        ; load input id and pw from memory
        LDR     R0, =InputID
        LDR     R1, [R0]              ; R1 = InputID value

        ; Store InputID into user_id_log immediately (logging the presented id)
        LDR     R12, =user_id_log
        STR     R1, [R12]

        LDR     R0, =InputPW
        LDR     R2, [R0]              ; R2 = InputPW value

        ; default access_level = 0 (user)
        LDR     R3, =access_level
        MOV     R4, #0
        STR     R4, [R3]

        ; --- Check Senior IDs first ---
        LDR     R5, =SeniorIDs        ; base of senior ID array
        MOV     R6, #5                ; loop counter
        MOV     R7, #0                ; index = 0

search_senior_loop
        CMP     R7, R6
        BGE     search_junior         ; not found in senior -> check junior

        LDR     R8, [R5, R7, LSL #2]  ; R8 = SeniorIDs[R7]
        CMP     R1, R8
        BNE     senior_next           ; no match -> next

        ; ID matches senior at index R7 -> check senior password
        LDR     R9, =SeniorPWs
        LDR     R10, [R9, R7, LSL #2] ; R10 = SeniorPWs[R7]
        CMP     R2, R10
        BNE     wrong_pw_senior       ; wrong password -> leave as user (or set status)

        ; password OK -> set access_level = 2
        MOV     R4, #2
        STR     R4, [R3]
        BX      LR

wrong_pw_senior
        ; optional: record wrong password attempt (and return)
        LDR     R11, =LastStatus
        MOV     R12, #2               ; 2 = WRONG_PASSWORD
        STR     R12, [R11]
        BX      LR

senior_next
        ADD     R7, R7, #1
        B       search_senior_loop

        ; --- Check Junior IDs ---
search_junior
        LDR     R5, =JuniorIDs
        MOV     R6, #5
        MOV     R7, #0

search_junior_loop
        CMP     R7, R6
        BGE     creds_done            ; not found in senior or junior -> default user (0)

        LDR     R8, [R5, R7, LSL #2]  ; R8 = JuniorIDs[R7]
        CMP     R1, R8
        BNE     junior_next

        ; ID matches junior at index R7 -> check junior password
        LDR     R9, =JuniorPWs
        LDR     R10, [R9, R7, LSL #2] ; R10 = JuniorPWs[R7]
        CMP     R2, R10
        BNE     wrong_pw_junior

        ; password OK -> set access_level = 1
        MOV     R4, #1
        STR     R4, [R3]
        BX      LR

wrong_pw_junior
        LDR     R11, =LastStatus
        MOV     R12, #2               ; 2 = WRONG_PASSWORD
        STR     R12, [R11]
        BX      LR

junior_next
        ADD     R7, R7, #1
        B       search_junior_loop

creds_done
        BX      LR
		
; -------------------------------------------------------------
; check_session_timeout
; Returns:
;   R0 = 0 ? session NOT expired ? allowed
;   R0 = 1 ? session expired ? deny access
; -------------------------------------------------------------
check_session_timeout
        LDR     R1, =session_counter
        LDR     R2, [R1]                 ; R2 = session_counter

        LDR     R3, =Max_session_timer
        LDR     R4, [R3]                 ; R4 = Max_session_timer

        CMP     R2, R4
        BGE     session_expired

session_ok
        MOV     R0, #0
        BX      LR

session_expired
        MOV     R0, #1
        BX      LR

		

; -------------------------------------------------------------
; feature1: Everyone can edit EnvTemp
; - logs feature access by setting bit0 in feature_accessed_log
; - writes LastStatus (0=OK,1=DENIED,...) into status_log
; - demonstrates an AND operation to isolate/check the bit
; -------------------------------------------------------------
feature1
		; ---- SESSION TIMEOUT CHECK ----
        BL      check_session_timeout
        CMP     R0, #1
        BEQ     feature1_deny_session     ; session expired ? deny

        LDR     R0, =access_level
        LDR     R1, [R0]              ; R1 = access_level (not restricted here)

        ; perform update (no access restriction)
        LDR     R2, =NewEnvTemp
        LDR     R3, [R2]              ; R3 = new value
        LDR     R4, =EnvTemp
        STR     R3, [R4]              ; EnvTemp = NewEnvTemp

        ; write status OK into LastStatus
        LDR     R5, =LastStatus
        MOV     R6, #0
        STR     R6, [R5]

        ; ---- Logging: set bit0 in feature_accessed_log ----
        LDR     R7, =feature_accessed_log
        LDR     R8, [R7]              ; R8 = current feature_accessed_log
        ORR     R8, R8, #1            ; enable bit0 (feature1)  -> R8 |= 1
        STR     R8, [R7]

        ; Demonstrate AND usage: isolate bit0 and check it's set
        AND     R9, R8, #1            ; R9 = R8 & 1  (AND operation)
        CMP     R9, #0
        ; if zero then something went wrong, but we proceed regardless
        ; (no branch here; AND demonstrated per request)

        ; copy LastStatus into status_log
        LDR     R10, =LastStatus
        LDR     R11, [R10]
        LDR     R12, =status_log
        STR     R11, [R12]
		
		; ---- INCREMENT SESSION COUNTER AFTER SUCCESS ----
        LDR     R0, =session_counter
        LDR     R1, [R0]
        ADD     R1, R1, #1
        STR     R1, [R0]

        BX      LR
		
feature1_deny_session
        LDR     R5, =LastStatus
        MOV     R6, #1                   ; ACCESS_DENIED
        STR     R6, [R5]

        ; log attempt
        LDR     R7, =feature_accessed_log
        LDR     R8, [R7]
        ORR     R8, R8, #1               ; mark feature1 attempted
        STR     R8, [R7]

        ; write status_log
        LDR     R10, =LastStatus
        LDR     R11, [R10]
        LDR     R12, =status_log
        STR     R11, [R12]

        BX      LR

; -------------------------------------------------------------
; feature2: Only junior (1) and senior (2) can edit CompressorCycle
; - logs feature access by setting bit1 in feature_accessed_log (using OR)
; - demonstrates an AND to isolate/check bit1
; - copies LastStatus into status_log
; -------------------------------------------------------------
feature2
        ; ---- SESSION TIMEOUT CHECK ----
        BL      check_session_timeout
        CMP     R0, #1
        BEQ     feature2_deny_session

        LDR     R0, =access_level
        LDR     R1, [R0]              ; R1 = access_level
        CMP     R1, #1
        BLT     feature2_deny         ; if access_level < 1 -> deny (user)

        ; allowed: update CompressorCycle from NewCompressorCycle
        LDR     R2, =NewCompressorCycle
        LDR     R3, [R2]
        LDR     R4, =CompressorCycle
        STR     R3, [R4]

        ; write OK
        LDR     R5, =LastStatus
        MOV     R6, #0
        STR     R6, [R5]

        ; ---- Logging: set bit1 in feature_accessed_log ----
        LDR     R7, =feature_accessed_log
        LDR     R8, [R7]              ; R8 = current log mask
        ORR     R8, R8, #2            ; enable bit1 (feature2) -> R8 |= 2
        STR     R8, [R7]

        ; copy LastStatus into status_log
        LDR     R10, =LastStatus
        LDR     R11, [R10]
        LDR     R12, =status_log
        STR     R11, [R12]
		
		; ---- INCREMENT SESSION COUNTER AFTER SUCCESS ----
        LDR     R0, =session_counter
        LDR     R1, [R0]
        ADD     R1, R1, #1
        STR     R1, [R0]

        BX      LR

feature2_deny
        LDR     R5, =LastStatus
        MOV     R6, #1                ; 1 = ACCESS_DENIED
        STR     R6, [R5]

        ; even on denied access, log attempted access
        LDR     R7, =feature_accessed_log
        LDR     R8, [R7]
        ORR     R8, R8, #2            ; mark that feature2 was attempted
        STR     R8, [R7]

        ; copy LastStatus into status_log
        LDR     R10, =LastStatus
        LDR     R11, [R10]
        LDR     R12, =status_log
        STR     R11, [R12]

        BX      LR
		
feature2_deny_session
        LDR     R5, =LastStatus
        MOV     R6, #1                   ; ACCESS_DENIED
        STR     R6, [R5]

        LDR     R7, =feature_accessed_log
        LDR     R8, [R7]
        ORR     R8, R8, #2               ; log attempt
        STR     R8, [R7]

        ; copy status
        LDR     R10, =LastStatus
        LDR     R11, [R10]
        LDR     R12, =status_log
        STR     R11, [R12]

        BX      LR

; -------------------------------------------------------------
; feature3: Only senior (2) can edit SecureMode
; - logs feature access by setting bit2 in feature_accessed_log
; - demonstrates AND to check bit2
; - copies LastStatus into status_log
; -------------------------------------------------------------
feature3
        ; ---- SESSION TIMEOUT CHECK ----
        BL      check_session_timeout
        CMP     R0, #1
        BEQ     feature3_deny_session
		
		
        LDR     R0, =access_level
        LDR     R1, [R0]
        CMP     R1, #2
        BEQ     feature3_allowed

        ; not senior -> deny
        LDR     R5, =LastStatus
        MOV     R6, #1
        STR     R6, [R5]
		
        ; copy LastStatus into status_log
        LDR     R10, =LastStatus
        LDR     R11, [R10]
        LDR     R12, =status_log
        STR     R11, [R12]

        BX      LR

feature3_allowed
        LDR     R2, =NewSecureMode
        LDR     R3, [R2]
        LDR     R4, =SecureMode
        STR     R3, [R4]

        ; write OK
        LDR     R5, =LastStatus
        MOV     R6, #0
        STR     R6, [R5]

        ; ---- Logging: set bit2 in feature_accessed_log ----
        LDR     R7, =feature_accessed_log
        LDR     R8, [R7]
        ORR     R8, R8, #4            ; enable bit2 (feature3) -> R8 |= 4
        STR     R8, [R7]


        ; copy LastStatus into status_log
        LDR     R10, =LastStatus
        LDR     R11, [R10]
        LDR     R12, =status_log
        STR     R11, [R12]
		
		; ---- INCREMENT SESSION COUNTER AFTER SUCCESS ----
        LDR     R0, =session_counter
        LDR     R1, [R0]
        ADD     R1, R1, #1
        STR     R1, [R0]

        BX      LR
		
feature3_deny_session
        LDR     R5, =LastStatus
        MOV     R6, #1                   ; ACCESS_DENIED
        STR     R6, [R5]

        ; log attempt
        LDR     R7, =feature_accessed_log
        LDR     R8, [R7]
        ORR     R8, R8, #4
        STR     R8, [R7]

        ; copy status
        LDR     R10, =LastStatus
        LDR     R11, [R10]
        LDR     R12, =status_log
        STR     R11, [R12]

        BX      LR

        AREA    Data, DATA, READWRITE

; -------------------------
; Configuration / Test Inputs
; Edit InputID and InputPW here to simulate a login.
; -------------------------
InputID                 DCD     2001        ; <-- change this to test (e.g., 1001 for senior)
InputPW                 DCD     3333        ; <-- change this to test (must match corresponding array)

; -------------------------
; Stored credentials
; 5 Senior IDs and passwords
; 5 Junior IDs and passwords
; -------------------------
SeniorIDs               DCD     1001, 1002, 1003, 1004, 1005
SeniorPWs               DCD     1111, 1212, 1313, 1414, 1515

JuniorIDs               DCD     2001, 2002, 2003, 2004, 2005
JuniorPWs               DCD     3333, 3434, 3535, 3636, 3737

; -------------------------
; Access level and status
; -------------------------
access_level            DCD     0           ; 0=user,1=junior,2=senior (will be set by check_credentials)
LastStatus              DCD     0           ; 0=OK,1=ACCESS_DENIED,2=WRONG_PASSWORD

; -------------------------
; Refrigerator features and "new" input values (editable from memory)
; - EnvTemp: average environmental temperature (feature1)
; - CompressorCycle: compressor cycle length / mode (feature2)
; - SecureMode: higher-restricted setting (feature3)
; -------------------------
EnvTemp                 DCD     5           ; current env temperature (example)
CompressorCycle         DCD     30          ; current compressor cycle (seconds)
SecureMode              DCD     0           ; secure setting (0=normal)

; Inputs to be written by test harness / user before calling feature functions:
NewEnvTemp              DCD     6           ; value feature1 will write to EnvTemp
NewCompressorCycle      DCD     25          ; value feature2 will write to CompressorCycle
NewSecureMode           DCD     1           ; value feature3 will write to SecureMode

; -------------------------
; Secure logs (new)
; user_id_log: records the presented InputID when login attempted
; feature_accessed_log: 32-bit bitmask (bit0->feature1, bit1->feature2, bit2->feature3)
; status_log: copy of LastStatus after a feature call
; -------------------------
user_id_log             DCD     0
feature_accessed_log    DCD     0
status_log              DCD     0
	
session_counter           DCD     0        ; increments after each successful feature
Max_session_timer         DCD     1        ; max allowed successful accesses per login


        END
