TITLE Smart City Traffic Congestion Monitoring System (MASM + Irvine32)

INCLUDE Irvine32.inc

; ==========================================
; CONSTANTS & STRUCTURE DEFINITION
; ==========================================
MAX_JUNCTIONS equ 20
HISTORY_SIZE  equ 5

; Define custom structure for Road Junction
Junction STRUCT
    JunctionID          DWORD ?    ; Unique ID
    VehicleCount        DWORD ?    ; Total vehicles
    CongestionLevel     DWORD ?    ; 1 = Low, 2 = Medium, 3 = High
    SignalStatus        DWORD ?    ; 0 = Red, 1 = Green
    EmergencyFlag       DWORD ?    ; 0 = No Emergency, 1 = Emergency Active
    WaitingTime         DWORD ?    ; Current waiting time in seconds
Junction ENDS

.data
    ; Core Storage
    junctionList    Junction MAX_JUNCTIONS DUP(<>)
    junctionCount   DWORD 0
    
    ; Debug/History Circular Buffer (Stores last 5 Junction IDs that triggered events)
    historyBuffer   DWORD HISTORY_SIZE DUP(0)
    historyIndex    DWORD 0

    ; Menu & UI Strings
    menuHeader      BYTE "===================================================", 0dh, 0ah,
                         "      SMART CITY TRAFFIC MONITORING SYSTEM         ", 0dh, 0ah,
                         "===================================================", 0dh, 0ah, 0
    menuPrompt      BYTE "1. Add New Junction Record", 0dh, 0ah,
                         "2. Update Congestion Level Dynamically", 0dh, 0ah,
                         "3. Search Junction by ID", 0dh, 0ah,
                         "4. Prioritize Emergency Vehicle Routes", 0dh, 0ah,
                         "5. Display All Junctions (Sorted by Congestion)", 0dh, 0ah,
                         "6. View System Metrics & Debug History", 0dh, 0ah,
                         "7. Exit System", 0dh, 0ah,
                         "Enter your choice (1-7): ", 0
                         
    invalidChoice   BYTE "Invalid choice! Please select between 1 and 7.", 0dh, 0ah, 0
    goodbyeMsg      BYTE "System shutting down safely. Goodbye!", 0dh, 0ah, 0
    pressKeyMsg     BYTE "Press any key to return to menu...", 0
    
    ; Data Input Prompts
    pID             BYTE "Enter Junction ID (Numeric): ", 0
    pVehicles       BYTE "Enter Vehicle Count: ", 0
    pEmerg          BYTE "Is there an Emergency Vehicle active? (1 = Yes, 0 = No): ", 0
    pWait           BYTE "Enter initial Waiting Time (seconds): ", 0
    pSearchID       BYTE "Enter Junction ID to find: ", 0
    pUpdateID       BYTE "Enter Junction ID to update: ", 0
    
    ; Status/Output Messages
    successAdd      BYTE "Junction successfully registered!", 0dh, 0ah, 0
    notFoundMsg     BYTE "Junction ID not found in system.", 0dh, 0ah, 0
    updateSuccess   BYTE "Congestion and waiting times successfully updated.", 0dh, 0ah, 0
    emergSuccess    BYTE "Emergency protocols initiated. Stack simulation complete.", 0dh, 0ah, 0
    listHeader      BYTE "ID       Vehicles   Congestion   Signal   Emergency   Waiting Time", 0dh, 0ah,
                         "------------------------------------------------------------------", 0
    msgLow          BYTE "Low     ", 0
    msgMed          BYTE "Medium  ", 0
    msgHigh         BYTE "High    ", 0
    msgRed          BYTE "Red  ", 0
    msgGreen        BYTE "Green", 0
    msgYes          BYTE "Active", 0
    msgNo           BYTE "None  ", 0
    spaces          BYTE "      ", 0
    
    ; Metrics Display Strings
    lblMetrics      BYTE "--- SYSTEM METRICS & RECENT HISTORY ---", 0dh, 0ah, 0
    lblAvgCong      BYTE "Average Congestion Level (1-3): ", 0
    lblTotalEmerg   BYTE "Total Emergency Alerts Active: ", 0
    lblHistory      BYTE "Last 5 modified Junction IDs (History Buffer): ", 0

.code
main PROC
    call Clrscr

menu_loop:
    call Clrscr
    mov edx, OFFSET menuHeader
    call WriteString
    mov edx, OFFSET menuPrompt
    call WriteString
    
    call ReadInt
    call Crlf
    
    cmp eax, 1
    je  opt_add
    cmp eax, 2
    je  opt_update
    cmp eax, 3
    je  opt_search
    cmp eax, 4
    je  opt_prioritize
    cmp eax, 5
    je  opt_display
    cmp eax, 6
    je  opt_metrics
    cmp eax, 7
    je  opt_exit
    
    ; Fallthrough: Invalid Choice
    mov edx, OFFSET invalidChoice
    call WriteString
    jmp pause_menu

opt_add:
    call AddJunction
    jmp pause_menu
opt_update:
    call UpdateCongestion
    jmp pause_menu
opt_search:
    call SearchJunction
    jmp pause_menu
opt_prioritize:
    call PrioritizeEmergency
    jmp pause_menu
opt_display:
    call DisplaySortedJunctions
    jmp pause_menu
opt_metrics:
    call ViewMetrics
    jmp pause_menu
opt_exit:
    mov edx, OFFSET goodbyeMsg
    call WriteString
    exit

pause_menu:
    call Crlf
    mov edx, OFFSET pressKeyMsg
    call WriteString
    call ReadChar
    jmp menu_loop

main ENDP

; ==========================================
; OPERATION A: ADD NEW JUNCTION RECORD
; ==========================================
AddJunction PROC
    pushad                      ; Save all registers to preserve state
    
    mov eax, junctionCount
    cmp eax, MAX_JUNCTIONS
    jae buf_full
    
    ; Calculate offset for current index: (junctionCount * TYPE Junction)
    mov ebx, TYPE Junction
    mul ebx
    lea esi, [junctionList + eax]
    
    ; Input Junction ID
    mov edx, OFFSET pID
    call WriteString
    call ReadInt
    mov (Junction PTR [esi]).JunctionID, eax
    push eax                    ; Save ID for history logging
    
    ; Input Vehicle Count
    mov edx, OFFSET pVehicles
    call WriteString
    call ReadInt
    mov (Junction PTR [esi]).VehicleCount, eax
    
    ; Input Emergency Status
    mov edx, OFFSET pEmerg
    call WriteString
    call ReadInt
    mov (Junction PTR [esi]).EmergencyFlag, eax
    
    ; Input Waiting Time
    mov edx, OFFSET pWait
    call WriteString
    call ReadInt
    mov (Junction PTR [esi]).WaitingTime, eax
    
    ; Default Signal Status to Red (0)
    mov (Junction PTR [esi]).SignalStatus, 0
    
    ; Run Operation A: Threshold Analysis Module to dynamically set Congestion Level
    mov eax, (Junction PTR [esi]).VehicleCount
    call AnalyzeCongestionThreshold
    mov (Junction PTR [esi]).CongestionLevel, eax
    
    ; Safely increment global count
    inc junctionCount
    
    ; Log this transaction to our historical tracking buffer
    pop eax
    call LogHistory
    
    mov edx, OFFSET successAdd
    call WriteString
    jmp short_exit

buf_full:
    ; Silent safety bypass if array space is filled
short_exit:
    popad                       ; Restore all registers seamlessly
    ret
AddJunction ENDP

; ==========================================
; THRESHOLD MODULE (Helper logic)
; Low < 10, Medium 10-30, High > 30 vehicles
; ==========================================
AnalyzeCongestionThreshold PROC
    ; Expects: EAX = Vehicle Count
    ; Returns: EAX = Evaluated Congestion Level (1, 2, or 3)
    cmp eax, 10
    jl  set_low
    cmp eax, 30
    jle set_med
    
    mov eax, 3                  ; High
    ret
set_low:
    mov eax, 1                  ; Low
    ret
set_med:
    mov eax, 2                  ; Medium
    ret
AnalyzeCongestionThreshold ENDP

; ==========================================
; OPERATION B: UPDATE CONGESTION DYNAMICALLY
; ==========================================
UpdateCongestion PROC
    pushad
    
    mov edx, OFFSET pUpdateID
    call WriteString
    call ReadInt
    
    ; Find entry location
    call FindJunctionOffset
    cmp eax, -1
    je  not_found
    
    lea esi, [junctionList + eax]
    
    ; Manipulate waiting time and traffic density using basic arithmetic operations
    mov edx, OFFSET pVehicles
    call WriteString
    call ReadInt
    mov (Junction PTR [esi]).VehicleCount, eax
    
    mov edx, OFFSET pWait
    call WriteString
    call ReadInt
    mov (Junction PTR [esi]).WaitingTime, eax
    
    ; Re-evaluate thresholds matching operational bounds
    mov eax, (Junction PTR [esi]).VehicleCount
    call AnalyzeCongestionThreshold
    mov (Junction PTR [esi]).CongestionLevel, eax
    
    ; History preservation update
    mov eax, (Junction PTR [esi]).JunctionID
    call LogHistory
    
    mov edx, OFFSET updateSuccess
    call WriteString
    jmp done
    
not_found:
    mov edx, OFFSET notFoundMsg
    call WriteString
done:
    popad
    ret
UpdateCongestion ENDP

; ==========================================
; OPERATION C: SEARCH JUNCTION BY ID
; ==========================================
SearchJunction PROC
    pushad
    
    mov edx, OFFSET pSearchID
    call WriteString
    call ReadInt
    
    call FindJunctionOffset
    cmp eax, -1
    je  no_find
    
    ; Display structured matching output record
    lea esi, [junctionList + eax]
    call Crlf
    mov edx, OFFSET listHeader
    call WriteString
    call PrintJunctionRow
    jmp exit_search
    
no_find:
    mov edx, OFFSET notFoundMsg
    call WriteString
    
exit_search:
    popad
    ret
SearchJunction ENDP

; ==========================================
; OPERATION D: PRIORITIZE EMERGENCY VEHICLE ROUTES
; Demonstrates stack activity during nested route-priority procedures
; ==========================================
PrioritizeEmergency PROC
    pushad
    
    mov ecx, junctionCount
    xor eax, eax
    lea esi, junctionList
    
    cmp ecx, 0
    je  exit_prio

prio_loop:
    ; Scan structural fields for flagged emergency vehicles
    cmp (Junction PTR [esi]).EmergencyFlag, 1
    jne next_prio
    
    ; Nested Procedure Setup: Call inner router optimization step
    ; Pushing diagnostic parameters onto the stack to track deep trace execution execution
    push (Junction PTR [esi]).JunctionID
    call OptimizeRouteSequence
    
    ; Force configuration modifiers: Override Signal Status to Green (1) & Zero Waiting Time
    mov (Junction PTR [esi]).SignalStatus, 1
    mov (Junction PTR [esi]).WaitingTime, 0
    
    ; Log update to systemic history tracker
    mov eax, (Junction PTR [esi]).JunctionID
    call LogHistory
    
next_prio:
    add esi, TYPE Junction
    loop prio_loop
    
    mov edx, OFFSET emergSuccess
    call WriteString

exit_prio:
    popad
    ret
PrioritizeEmergency ENDP

; Nested inner utility function illustrating stacked frame visibility
OptimizeRouteSequence PROC
    push ebp
    mov ebp, esp
    
    ; Simulated routing computation block
    ; Stack contents contain: [ebp] -> Old EBP, [ebp+4] -> Return Address, [ebp+8] -> JunctionID
    mov eax, [ebp + 8] 
    
    pop ebp
    ret 4                       ; Safely unwind the stacked parameter
OptimizeRouteSequence ENDP

; ==========================================
; OPERATION E: DISPLAY ALL JUNCTIONS IN SORTED ORDER
; Uses bubble sort logic over structural fields
; ==========================================
DisplaySortedJunctions PROC
    pushad
    
    mov ecx, junctionCount
    cmp ecx, 0
    je  empty_list
    cmp ecx, 1
    je  print_only              ; No sorting action required for single items
    
    ; Bubble Sort based on CongestionLevel descending
    dec ecx                     ; Outer loop counter size limit
outer_loop:
    push ecx
    lea esi, junctionList
    
inner_loop:
    mov eax, (Junction PTR [esi]).CongestionLevel
    mov ebx, (Junction PTR [esi + TYPE Junction]).CongestionLevel
    cmp eax, ebx
    jae no_swap                 ; If higher or equal, layout order is maintained
    
    ; Perform a raw byte-level structural data field swap 
    push ecx
    mov ecx, TYPE Junction
    lea edi, [esi + TYPE Junction]
swap_byte:
    mov al, [esi]
    mov bl, [edi]
    mov [esi], bl
    mov [edi], al
    inc esi
    inc edi
    loop swap_byte
    
    pop ecx
    ; Readjust base array pointer offsets back to original position after iteration swaps
    sub esi, TYPE Junction
    
no_swap:
    add esi, TYPE Junction
    loop inner_loop
    
    pop ecx
    loop outer_loop

print_only:
    mov edx, OFFSET listHeader
    call WriteString
    
    mov ecx, junctionCount
    lea esi, junctionList
display_loop:
    call PrintJunctionRow
    add esi, TYPE Junction
    loop display_loop
    jmp exit_disp

empty_list:
    mov edx, OFFSET listHeader
    call WriteString
    
exit_disp:
    popad
    ret
DisplaySortedJunctions ENDP

; ==========================================
; OPERATION C & F: VIEW METRICS & DEBUG HISTORY
; Handles tracking of system metrics and circular logs
; ==========================================
ViewMetrics PROC
    pushad
    
    mov edx, OFFSET lblMetrics
    call WriteString
    call Crlf
    
    ; 1. Calculate Average Congestion
    mov edx, OFFSET lblAvgCong
    call WriteString
    
    mov ecx, junctionCount
    cmp ecx, 0
    je  zero_metrics
    
    xor edx, edx
    xor eax, eax
    lea esi, junctionList
calc_avg:
    add eax, (Junction PTR [esi]).CongestionLevel
    add esi, TYPE Junction
    loop calc_avg
    
    xor edx, edx
    div junctionCount           ; EAX = Sum / Count
    call WriteDec
    call Crlf
    jmp calc_emerg
    
zero_metrics:
    mov eax, 0
    call WriteDec
    call Crlf

calc_emerg:
    ; 2. Count Total Active Emergency Alerts
    mov edx, OFFSET lblTotalEmerg
    call WriteString
    
    mov ecx, junctionCount
    xor ebx, ebx
    lea esi, junctionList
    cmp ecx, 0
    je  print_emerg
    
count_em:
    cmp (Junction PTR [esi]).EmergencyFlag, 1
    jne skip_em
    inc ebx
skip_em:
    add esi, TYPE Junction
    loop count_em

print_emerg:
    mov eax, ebx
    call WriteDec
    call Crlf
    call Crlf
    
    ; 3. Print last five history logging operations (Operation F)
    mov edx, OFFSET lblHistory
    call WriteString
    
    mov ecx, HISTORY_SIZE
    mov esi, 0
print_hist:
    mov eax, historyBuffer[esi * 4]
    call WriteDec
    mov edx, OFFSET spaces
    call WriteString
    inc esi
    loop print_hist
    call Crlf

    popad
    ret
ViewMetrics ENDP

; ==========================================
; REUSABLE UTILITY PROCEDURES
; ==========================================

; Searches for a Junction by ID provided in EAX
; Returns data index offset in EAX, or -1 if missing
FindJunctionOffset PROC
    ; Expects: EAX = Target Junction ID
    ; Returns: EAX = Offset index value, or -1
    push ecx
    push edx
    push esi
    
    mov edx, eax                ; Target ID safely copied to EDX
    mov ecx, junctionCount
    xor ebx, ebx                ; Loop index offset trackers
    lea esi, junctionList
    
search_loop:
    cmp ecx, 0
    je  not_found_idx
    
    mov eax, (Junction PTR [esi]).JunctionID
    cmp eax, edx
    je  found_idx
    
    add esi, TYPE Junction
    add ebx, TYPE Junction
    loop search_loop

not_found_idx:
    mov eax, -1
    jmp exit_search_idx

found_idx:
    mov eax, ebx                ; Return matching offset index array byte positioning

exit_search_idx:
    pop esi
    pop edx
    pop ecx
    ret
FindJunctionOffset ENDP

; Formats and outputs a single row of a junction record
PrintJunctionRow PROC
    pushad
    
    ; 1. Print ID
    mov eax, (Junction PTR [esi]).JunctionID
    call WriteDec
    mov edx, OFFSET spaces
    call WriteString
    
    ; 2. Print Vehicle Count
    mov eax, (Junction PTR [esi]).VehicleCount
    call WriteDec
    mov edx, OFFSET spaces
    call WriteString
    
    ; 3. Print Categorized Congestion Text
    mov eax, (Junction PTR [esi]).CongestionLevel
    cmp eax, 1
    je  pr_low
    cmp eax, 2
    je  pr_med
    
    mov edx, OFFSET msgHigh
    call WriteString
    jmp print_signal
pr_low:
    mov edx, OFFSET msgLow
    call WriteString
    jmp print_signal
pr_med:
    mov edx, OFFSET msgMed
    call WriteString

print_signal:
    ; 4. Print Signal Status Text
    mov eax, (Junction PTR [esi]).SignalStatus
    cmp eax, 1
    je  pr_green
    mov edx, OFFSET msgRed
    call WriteString
    jmp print_emerg_flag
pr_green:
    mov edx, OFFSET msgGreen
    call WriteString

print_emerg_flag:
    mov edx, OFFSET spaces
    call WriteString
    
    ; 5. Print Emergency Status Text
    mov eax, (Junction PTR [esi]).EmergencyFlag
    cmp eax, 1
    je  pr_yes
    mov edx, OFFSET msgNo
    call WriteString
    jmp print_wait
pr_yes:
    mov edx, OFFSET msgYes
    call WriteString

print_wait:
    mov edx, OFFSET spaces
    call WriteString
    
    ; 6. Print Current Target Waiting Time
    mov eax, (Junction PTR [esi]).WaitingTime
    call WriteDec
    call Crlf
    
    popad
    ret
PrintJunctionRow ENDP

; Circular logger for storing the last 5 active tracking operations
LogHistory PROC
    ; Expects: EAX = Junction ID to log
    push ebx
    push edx
    
    mov ebx, historyIndex
    mov historyBuffer[ebx * 4], eax
    
    ; Manage circular tracking structure bounds limit
    inc ebx
    cmp ebx, HISTORY_SIZE
    jne save_idx
    xor ebx, ebx                ; Reset buffer tracking pointer bounds index to 0
    
save_idx:
    mov historyIndex, ebx
    pop edx
    pop ebx
    ret
LogHistory ENDP

END main