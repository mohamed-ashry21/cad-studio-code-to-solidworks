' ============================================================================
'  CAD Studio interpreter for SOLIDWORKS (2020+)
'
'  Builds parts, an assembly and its mates from a design written in CAD Studio.
'  The design is a list of simple commands (one per line). This macro reads it
'  from Documents\CAD_Studio\design.txt, or uses the copy embedded at the end
'  of this file when CAD Studio produced the macro with the design inside.
'
'  Commands (mm, Y up = SolidWorks frame; ax is x, y or z; c1 c2 are the two
'  other coordinates in order: x -> (y,z), y -> (x,z), z -> (x,y)):
'    PROJECT name                         output folder Documents\name
'    PART name r g b transparency         start a part (colour 0..1)
'    BOX cut x0 x1 y0 y1 z0 z1            block; cut = 1 removes material
'    CYL cut ax c1 c2 a0 a1 dia inner     cylinder or tube along ax
'    POLY cut ax a0 a1 n u1 v1 ... un vn  prism of a closed outline
'    GEAR ax c1 c2 a0 a1 teeth module bore phase pressureAngle backlash
'    JOINT name ax c1 c2                  reference axis for a joint
'    ENDPART
'    ASM name / COMP part / FIX part / LOCK child parent
'    REVOLUTE child parent joint ax       turns about the joint axis
'    GEARMATE partA jointA partB jointB teethA teethB
'    ENDASM
' ============================================================================
Option Explicit

Dim swApp As Object
Dim OUT_DIR As String
Dim gLog As String
Dim gStep As String
Dim gSk As Object
Dim gAsm As Object
Dim gLineMethod As Long
Dim gPl As Object
Dim gA(12) As Double, gConv As Long, gBase$
Dim gEmb As String
Dim gFiles As Object, gJ As Object, gComp As Object
Dim gFeat As Long
Dim gTitles As Collection

' Run this one: F5 or Tools > Macro > Run > main
Sub main()
    On Error GoTo Failed
    Set swApp = Application.SldWorks
    Set gPl = CreateObject("Scripting.Dictionary")
    Set gFiles = CreateObject("Scripting.Dictionary")
    Set gJ = CreateObject("Scripting.Dictionary")
    Set gComp = CreateObject("Scripting.Dictionary")
    Set gTitles = New Collection
    gStep = "reading the design"
    Dim txt$, src$
    gEmb = ""
    LoadEmbedded
    If gEmb <> "" Then
        txt = gEmb: src = "the design inside this macro"
    Else
        src = Environ("USERPROFILE") & "\Documents\CAD_Studio\design.txt"
        txt = ReadAll(src)
    End If
    If Trim(txt) = "" Then
        MsgBox "No design found." & vbCrLf & "Expected: " & src & vbCrLf & _
               "Use Send to SolidWorks in CAD Studio, or paste a macro that has the design inside.", vbExclamation
        Exit Sub
    End If
    gStep = "finding templates"
    Dim tmplPart$, tmplAsm$
    tmplPart = FindTemplate(1, 8, ".prtdot")
    tmplAsm = FindTemplate(2, 9, ".asmdot")
    If tmplPart = "" Or tmplAsm = "" Then
        MsgBox "Could not find the SOLIDWORKS part/assembly templates." & vbCrLf & _
               "Check Tools > Options > Default Templates.", vbCritical
        Exit Sub
    End If
    OUT_DIR = Environ("USERPROFILE") & "\Documents\CAD_Studio_Output\"

    Dim lines As Variant, i&, ln$, t As Variant, d As Object, cur$, asmName$, nParts&
    lines = Split(Replace(txt, vbCr, ""), vbLf)
    For i = 0 To UBound(lines)
        ln = Trim(lines(i))
        If ln = "" Then GoTo nextLine
        If Left(ln, 1) = "#" Then GoTo nextLine
        t = Split(ln, " ")
        gStep = "design line " & (i + 1) & " (" & Left(ln, 50) & ")"
        Select Case UCase(t(0))
            Case "PROJECT"
                OUT_DIR = Environ("USERPROFILE") & "\Documents\" & t(1) & "\"
                If Dir(OUT_DIR, vbDirectory) = "" Then MkDir OUT_DIR
                CloseDir
            Case "PART"
                Set d = NewPart(tmplPart): cur = t(1): gFeat = 0
                Colour d, V(t, 2), V(t, 3), V(t, 4), V(t, 5)
            Case "BOX"
                gFeat = gFeat + 1
                BoxG d, V(t, 2), V(t, 3), V(t, 4), V(t, 5), V(t, 6), V(t, 7), "F" & gFeat, (t(1) = "1")
            Case "CYL"
                gFeat = gFeat + 1
                FCyl d, CStr(t(2)), V(t, 3), V(t, 4), V(t, 5), V(t, 6), V(t, 7), V(t, 8), "F" & gFeat, (t(1) = "1")
            Case "POLY"
                gFeat = gFeat + 1
                Dim n&, k&, pu() As Double, pv() As Double
                n = CLng(t(5))
                ReDim pu(n - 1): ReDim pv(n - 1)
                For k = 0 To n - 1
                    pu(k) = V(t, 6 + 2 * k): pv(k) = V(t, 7 + 2 * k)
                Next
                FPoly d, CStr(t(2)), V(t, 3), V(t, 4), pu, pv, n, "F" & gFeat, (t(1) = "1")
            Case "GEAR"
                gFeat = gFeat + 1
                FGear d, CStr(t(1)), V(t, 2), V(t, 3), V(t, 4), V(t, 5), CLng(t(6)), V(t, 7), V(t, 8), V(t, 9), _
                      V(t, 10), V(t, 11), "F" & gFeat
            Case "JOINT"
                FJoint d, cur, CStr(t(1)), CStr(t(2)), V(t, 3), V(t, 4)
            Case "ENDPART"
                gStep = "saving part " & cur
                SaveDoc d, OUT_DIR & cur & ".SLDPRT"
                gFiles(cur) = OUT_DIR & cur & ".SLDPRT"
                gTitles.Add d.GetTitle
                nParts = nParts + 1
            Case "ASM"
                asmName = t(1)
                Set gAsm = swApp.NewDocument(tmplAsm, 0, 0, 0)
                If gAsm Is Nothing Then Err.Raise 1005, , "could not create the assembly from template " & tmplAsm
            Case "COMP"
                If Not gFiles.Exists(CStr(t(1))) Then Err.Raise 1010, , "no part called " & t(1)
                gComp.Add CStr(t(1)), AddComp(CStr(gFiles(CStr(t(1)))))
            Case "FIX"
                gAsm.ClearSelection2 True
                gComp(CStr(t(1))).Select4 False, Nothing, False
                gAsm.FixComponent
                gAsm.ClearSelection2 True
            Case "LOCK"
                gAsm.ForceRebuild3 False
                Lock3 gComp(CStr(t(1))), gComp(CStr(t(2)))
            Case "REVOLUTE"
                Dim jn$, pp$: jn = t(3)
                Mate gComp(CStr(t(1))), jn & "Axis", gComp(CStr(t(2))), jn & "Axis", 0
                pp = PerpPlane(CStr(t(4)))
                Mate gComp(CStr(t(1))), pp, gComp(CStr(t(2))), pp, 0
                Mate gComp(CStr(t(1))), CStr(gJ(t(1) & "|" & jn)), gComp(CStr(t(2))), CStr(gJ(t(2) & "|" & jn)), 0, , , True
            Case "GEARMATE"
                Mate gComp(CStr(t(1))), t(2) & "Axis", gComp(CStr(t(3))), t(4) & "Axis", 10, V(t, 5), V(t, 6)
            Case "ENDASM"
                gStep = "saving the assembly"
                gAsm.ForceRebuild3 False
                gAsm.ShowNamedView2 "*Isometric", 7
                gAsm.ViewZoomtofit2
                Dim e&, w&
                gAsm.Extension.SaveAs OUT_DIR & asmName & ".SLDASM", 0, 1, Nothing, e, w
                If e <> 0 Then gLog = gLog & "assembly save error " & e & vbCrLf
                ' close the part windows (the assembly keeps them loaded) and show the assembly
                Dim ttl As Variant
                For Each ttl In gTitles
                    swApp.CloseDoc CStr(ttl)
                Next
                Dim ae&
                swApp.ActivateDoc3 gAsm.GetTitle, False, 0, ae
            Case Else
                gLog = gLog & "line " & (i + 1) & ": unknown command " & t(0) & vbCrLf
        End Select
nextLine:
    Next
    MsgBox "Built " & nParts & " parts" & IIf(asmName <> "", " and " & asmName & ".SLDASM", "") & " in:" & vbCrLf & OUT_DIR & _
           IIf(gLog <> "", vbCrLf & vbCrLf & "Warnings:" & vbCrLf & gLog, ""), IIf(gLog <> "", vbExclamation, vbInformation)
    Exit Sub
Failed:
    MsgBox "CAD Studio macro stopped at: " & gStep & vbCrLf & vbCrLf & _
           "Error " & Err.Number & ": " & Err.Description & vbCrLf & vbCrLf & gLog, vbCritical
End Sub

Function V(t As Variant, i&) As Double
    If i > UBound(t) Then Err.Raise 1011, , "missing number " & i & " on this line"
    V = Val(t(i))
End Function

Function ReadAll(f$) As String
    If Dir(f) = "" Then ReadAll = "": Exit Function
    Dim n&, s$
    n = FreeFile
    Open f For Binary Access Read As #n
    s = Space(LOF(n))
    Get #n, , s
    Close #n
    ReadAll = s
End Function

Sub CloseDir(Optional dummy As Long = 0)
    Dim dd As Object, pth$, tl$
    Set dd = swApp.GetFirstDocument
    Do While Not dd Is Nothing
        pth = LCase(dd.GetPathName): tl = dd.GetTitle
        Set dd = dd.GetNext
        If pth <> "" And InStr(pth, LCase(OUT_DIR)) = 1 Then swApp.CloseDoc tl
    Loop
End Sub

Function PerpPlane(ax$) As String
    If ax = "x" Then PerpPlane = "RIGHT" Else If ax = "y" Then PerpPlane = "TOP" Else PerpPlane = "FRONT"
End Function

' model point from (axis position a, cross coordinates c1, c2)
Function P3(ax$, a#, c1#, c2#) As Variant
    Dim r(2) As Double
    If ax = "x" Then
        r(0) = a: r(1) = c1: r(2) = c2
    ElseIf ax = "y" Then
        r(0) = c1: r(1) = a: r(2) = c2
    Else
        r(0) = c1: r(1) = c2: r(2) = a
    End If
    P3 = r
End Function

Sub FCyl(d As Object, ax$, c1#, c2#, a0#, a1#, dia#, inner#, nm$, isCut As Boolean)
    Dim pl$, sk As Object, am#, q As Variant
    am = (a0 + a1) / 2
    pl = PlaneAt(d, PerpPlane(ax), am, nm & "_pl")
    q = P3(ax, am, c1, c2)
    SkOpen d, pl: SkCircle d, CDbl(q(0)), CDbl(q(1)), CDbl(q(2)), dia
    If inner > 0 Then SkCircle d, CDbl(q(0)), CDbl(q(1)), CDbl(q(2)), inner
    Set sk = SkClose(d)
    If isCut Then Cut d, sk, Abs(a1 - a0) Else Boss d, sk, Abs(a1 - a0)
End Sub

Sub FPoly(d As Object, ax$, a0#, a1#, pu() As Double, pv() As Double, n&, nm$, isCut As Boolean)
    Dim pl$, sk As Object, am#, q As Variant, s As Variant, i&, uu() As Double, vv() As Double
    am = (a0 + a1) / 2
    pl = PlaneAt(d, PerpPlane(ax), am, nm & "_pl")
    SkOpen d, pl
    ReDim uu(n - 1): ReDim vv(n - 1)
    For i = 0 To n - 1
        q = P3(ax, am, pu(i), pv(i))
        s = SkPt(CDbl(q(0)), CDbl(q(1)), CDbl(q(2)))
        uu(i) = s(0): vv(i) = s(1)
    Next
    SkPolyUV d, uu, vv, n
    Set sk = SkClose(d)
    If isCut Then Cut d, sk, Abs(a1 - a0) Else Boss d, sk, Abs(a1 - a0)
End Sub

' spur gear: outline in the plane across ax, tooth 0 towards +c1, turned by phaseDeg towards +c2
Sub FGear(d As Object, ax$, c1#, c2#, a0#, a1#, z&, m#, bore#, phaseDeg#, paDeg#, backlash#, nm$)
    Dim pa#, r#, ra#, rf#, rb#, r0#, s#, hb#, stp#, c#, ph#, am#
    Const NF As Long = 5
    pa = paDeg * 3.14159265358979 / 180
    r = m * z / 2: ra = r + m: rf = r - 1.25 * m: rb = r * Cos(pa)
    r0 = MaxD(rb, rf)
    s = 3.14159265358979 * m / 2 - backlash * m / 2
    hb = s / (2 * r) + Inv(pa)
    stp = 2 * 3.14159265358979 / z
    ph = phaseDeg * 3.14159265358979 / 180
    Dim fr(NF) As Double, ft(NF) As Double, i&, k&
    For i = 0 To NF
        fr(i) = r0 + (ra - r0) * i / NF
        ft(i) = hb - Inv(ACos(rb / fr(i)))
    Next
    Dim n&, px() As Double, py() As Double
    ReDim px(z * (2 * NF + 6)): ReDim py(z * (2 * NF + 6))
    For k = 0 To z - 1
        c = k * stp + ph
        px(n) = rf * Cos(c - stp / 2): py(n) = rf * Sin(c - stp / 2): n = n + 1
        If r0 > rf + 0.000001 Then px(n) = rf * Cos(c - ft(0)): py(n) = rf * Sin(c - ft(0)): n = n + 1
        For i = 0 To NF
            px(n) = fr(i) * Cos(c - ft(i)): py(n) = fr(i) * Sin(c - ft(i)): n = n + 1
        Next
        For i = NF To 0 Step -1
            px(n) = fr(i) * Cos(c + ft(i)): py(n) = fr(i) * Sin(c + ft(i)): n = n + 1
        Next
        If r0 > rf + 0.000001 Then px(n) = rf * Cos(c + ft(0)): py(n) = rf * Sin(c + ft(0)): n = n + 1
    Next
    am = (a0 + a1) / 2
    Dim pl$, q As Variant, sp As Variant, j&, m2&, uu() As Double, vv() As Double, tol#
    tol = (0.02 * m) ^ 2
    pl = PlaneAt(d, PerpPlane(ax), am, nm & "_pl")
    SkOpen d, pl
    ReDim uu(n): ReDim vv(n)
    For i = 0 To n - 1
        j = (i + 1) Mod n
        If (px(i) - px(j)) ^ 2 + (py(i) - py(j)) ^ 2 > tol Then
            q = P3(ax, am, c1 + px(i), c2 + py(i))
            sp = SkPt(CDbl(q(0)), CDbl(q(1)), CDbl(q(2)))
            uu(m2) = sp(0): vv(m2) = sp(1): m2 = m2 + 1
        End If
    Next
    SkPolyUV d, uu, vv, m2
    If bore > 0 Then
        q = P3(ax, am, c1, c2)
        SkCircle d, CDbl(q(0)), CDbl(q(1)), CDbl(q(2)), bore
    End If
    Dim sk As Object
    Set sk = SkClose(d): sk.Name = nm & "_Gear"
    Boss d, sk, Abs(a1 - a0)
End Sub

' reference axis <name>Axis along ax through (c1, c2); remembers the plane that contains it
Sub FJoint(d As Object, part$, jn$, ax$, c1#, c2#)
    Dim p1$, p2$
    If ax = "x" Then
        p1 = PlaneAt(d, "TOP", c1, jn & "P"): p2 = PlaneAt(d, "FRONT", c2, jn & "Q")
    ElseIf ax = "y" Then
        p1 = PlaneAt(d, "RIGHT", c1, jn & "P"): p2 = PlaneAt(d, "FRONT", c2, jn & "Q")
    Else
        p1 = PlaneAt(d, "RIGHT", c1, jn & "P"): p2 = PlaneAt(d, "TOP", c2, jn & "Q")
    End If
    AxisOf d, p1, p2, jn & "Axis"
    gJ(part & "|" & jn) = p1
End Sub


' ============================ shared helpers ================================
Function FindTemplate(docType&, prefIdx&, ext$) As String
    Dim t$
    On Error Resume Next
    t = swApp.GetUserPreferenceStringValue(prefIdx)
    If t = "" Or Dir(t) = "" Then t = swApp.GetDocumentTemplate(docType, "", 0, 0, 0)
    If t = "" Or Dir(t) = "" Then
        Dim folders As Variant, fo As Variant, fn$
        folders = Split(swApp.GetUserPreferenceStringValue(0), ";")   ' template folders
        For Each fo In folders
            If fo <> "" Then
                If Right(fo, 1) <> "\" Then fo = fo & "\"
                fn = Dir(fo & "*" & ext)
                If fn <> "" Then t = fo & fn: Exit For
            End If
        Next
    End If
    If t = "" Or Dir(t) = "" Then
        fn = Dir("C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2025\templates\*" & ext)
        If fn <> "" Then t = "C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2025\templates\" & fn
    End If
    If Dir(t) = "" Then t = ""
    FindTemplate = t
End Function

Function NewPart(tmpl$) As Object
    Dim d As Object
    Set d = swApp.NewDocument(tmpl, 0, 0, 0)
    If d Is Nothing Then Err.Raise 1001, , "could not create a new part from template " & tmpl
    d.SketchManager.AddToDB = True
    d.SketchManager.DisplayWhenAdded = False
    ' rename default planes so mates never depend on the UI language
    Dim f As Object, k&
    Set f = d.FirstFeature
    Do While Not f Is Nothing
        If f.GetTypeName2 = "RefPlane" Then
            k = k + 1
            If k = 1 Then f.Name = "FRONT": gPl(d.GetTitle & "|FRONT") = "2|0"
            If k = 2 Then f.Name = "TOP": gPl(d.GetTitle & "|TOP") = "1|0"
            If k = 3 Then f.Name = "RIGHT": gPl(d.GetTitle & "|RIGHT") = "0|0"
            If k = 3 Then Exit Do
        End If
        Set f = f.GetNextFeature
    Loop
    Set NewPart = d
End Function

Function Feat(d As Object, nm$) As Object
    Set Feat = d.FeatureByName(nm)
    If Feat Is Nothing Then Err.Raise 1002, , "feature '" & nm & "' not found in " & d.GetTitle
End Function

Function LastFeat(d As Object) As Object
    Set LastFeat = d.FeatureByPositionReverse(0)
End Function

Function PlaneAt(d As Object, base$, c#, nm$) As String
    If Abs(c) < 0.000001 Then PlaneAt = base: Exit Function
    Dim idx&, f As Object, rp As Object, t As Variant, flip&
    If base = "RIGHT" Then idx = 9
    If base = "TOP" Then idx = 10
    If base = "FRONT" Then idx = 11
    For flip = 0 To 1
        d.ClearSelection2 True
        Feat(d, base).Select2 False, 0
        Set f = d.FeatureManager.InsertRefPlane(8 + 256 * flip, Abs(c) / 1000#, 0, 0, 0, 0)
        If Not f Is Nothing Then
            Set rp = f.GetSpecificFeature2
            t = rp.Transform.ArrayData
            If Abs(t(idx) * 1000# - c) < 0.001 Then
                f.Name = nm
                gPl(d.GetTitle & "|" & nm) = (idx - 9) & "|" & Replace(CStr(c), ",", ".")
                d.ClearSelection2 True
                f.Select2 False, 0
                d.BlankRefGeom
                PlaneAt = nm
                d.ClearSelection2 True
                Exit Function
            End If
            d.ClearSelection2 True
            f.Select2 False, 0
            d.EditDelete
        End If
    Next
    gLog = gLog & d.GetTitle & ": could not place plane " & nm & vbCrLf
    PlaneAt = base
End Function

Function AxisOf(d As Object, p1$, p2$, nm$) As String
    d.ClearSelection2 True
    Feat(d, p1).Select2 False, 0
    Feat(d, p2).Select2 True, 0
    If Not d.InsertAxis2(True) Then Err.Raise 1003, , "could not create axis " & nm & " in " & d.GetTitle
    LastFeat(d).Name = nm
    d.ClearSelection2 True
    AxisOf = nm
End Function

Sub SkOpen(d As Object, plane$)
    d.ClearSelection2 True
    Feat(d, plane).Select2 False, 0
    d.SketchManager.InsertSketch True
    Set gSk = d.SketchManager.ActiveSketch
    If gSk Is Nothing Then Err.Raise 1004, , "could not open a sketch on " & plane & " in " & d.GetTitle
    ' --- model -> sketch conversion done here, without MathPoint objects ---
    Dim key$, ax&, c#, parts As Variant
    key = d.GetTitle & "|" & plane
    If Not gPl.Exists(key) Then Err.Raise 1009, , "unknown plane " & plane & " in " & d.GetTitle
    parts = Split(gPl(key), "|")
    ax = CLng(parts(0)): c = Val(parts(1))
    If ax = 0 Then gBase = "RIGHT" Else If ax = 1 Then gBase = "TOP" Else gBase = "FRONT"
    Dim arr As Variant, i&, ok As Boolean
    On Error Resume Next
    arr = gSk.ModelToSketchTransform.ArrayData
    On Error GoTo 0
    gConv = -1
    If IsArray(arr) Then
        For i = 0 To 12: gA(i) = arr(i): Next
        If gA(12) = 0 Then gA(12) = 1
        ' test point in the plane and one 10 mm off it: sketch z must be 0 and +-10
        Dim pin(2) As Double, pof(2) As Double, conv&, zi#, zo#
        pin(0) = 31: pin(1) = 47: pin(2) = 59: pin(ax) = c
        pof(0) = pin(0): pof(1) = pin(1): pof(2) = pin(2): pof(ax) = c + 10
        For conv = 0 To 1
            gConv = conv
            zi = SkPtRaw(pin(0), pin(1), pin(2), 2): zo = SkPtRaw(pof(0), pof(1), pof(2), 2)
            If Abs(zi) < 0.00001 And Abs(Abs(zo) - 0.01) < 0.00001 Then Exit For
            gConv = -1
        Next
    End If
    If gConv = -1 Then gConv = 9          ' fallback: fixed table for the 3 plane orientations
End Sub

Function SkPtRaw(x#, y#, z#, comp&) As Double
    Dim px#, py#, pz#
    px = x / 1000#: py = y / 1000#: pz = z / 1000#
    Select Case gConv
        Case 0   ' row-vector convention: p' = p*R*s + t
            SkPtRaw = (px * gA(comp) + py * gA(3 + comp) + pz * gA(6 + comp)) * gA(12) + gA(9 + comp)
        Case 1   ' column-vector convention: p' = R*p*s + t
            SkPtRaw = (px * gA(3 * comp) + py * gA(3 * comp + 1) + pz * gA(3 * comp + 2)) * gA(12) + gA(9 + comp)
        Case Else
            Select Case gBase
                Case "FRONT": SkPtRaw = Choose(comp + 1, px, py, 0#)
                Case "TOP": SkPtRaw = Choose(comp + 1, px, -pz, 0#)
                Case Else: SkPtRaw = Choose(comp + 1, -pz, py, 0#)
            End Select
    End Select
End Function

Function SkPt(x#, y#, z#) As Variant
    Dim r(2) As Double
    r(0) = SkPtRaw(x, y, z, 0): r(1) = SkPtRaw(x, y, z, 1): r(2) = 0#
    SkPt = r
End Function

Sub SkCircle(d As Object, x#, y#, z#, dia#)
    Dim c As Variant
    c = SkPt(x, y, z)
    d.SketchManager.CreateCircleByRadius c(0), c(1), 0, dia / 2000#
End Sub

Sub SkRect(d As Object, x1#, y1#, z1#, x2#, y2#, z2#)
    ' rectangle in the sketch plane spanned by the two model corners
    Dim a As Variant, b As Variant
    a = SkPt(x1, y1, z1): b = SkPt(x2, y2, z2)
    Dim u(3) As Double, v(3) As Double
    u(0) = a(0): v(0) = a(1)
    u(1) = b(0): v(1) = a(1)
    u(2) = b(0): v(2) = b(1)
    u(3) = a(0): v(3) = b(1)
    SkPolyUV d, u, v, 4
End Sub

Function MkLine(d As Object, ByVal x1 As Double, ByVal y1 As Double, ByVal x2 As Double, ByVal y2 As Double) As Object
    Dim s As Object
    Set s = d.SketchManager.CreateLine(x1, y1, 0#, x2, y2, 0#)
    If s Is Nothing Then
        d.SketchManager.AddToDB = False
        Set s = d.SketchManager.CreateLine(x1, y1, 0#, x2, y2, 0#)
        d.SketchManager.AddToDB = True
        If Not s Is Nothing Then gLineMethod = 1
    End If
    If s Is Nothing Then Err.Raise 1007, , "could not draw a sketch line in " & d.GetTitle & _
        " (" & Format(x1 * 1000, "0.0") & "," & Format(y1 * 1000, "0.0") & " -> " & _
        Format(x2 * 1000, "0.0") & "," & Format(y2 * 1000, "0.0") & " mm)"
    Set MkLine = s
End Function

Sub SkPolyUV(d As Object, u() As Double, v() As Double, n&)
    Dim segs() As Object, i&, j&, k&
    ReDim segs(n - 1)
    For i = 0 To n - 1
        j = (i + 1) Mod n
        Set segs(k) = MkLine(d, u(i), v(i), u(j), v(j))
        k = k + 1
    Next
    Dim p1 As Object, p2 As Object
    For i = 0 To k - 1
        j = (i + 1) Mod k
        Set p1 = segs(i).GetEndPoint2
        Set p2 = segs(j).GetStartPoint2
        On Error Resume Next
        d.ClearSelection2 True
        p1.Select4 False, Nothing
        p2.Select4 True, Nothing
        d.SketchAddConstraints "sgMERGEPOINTS"
        On Error GoTo 0
    Next
    d.ClearSelection2 True
End Sub

Function SkClose(d As Object) As Object
    d.SketchManager.InsertSketch True
    Set SkClose = LastFeat(d)
End Function

Sub Boss(d As Object, sk As Object, L#)
    Dim f As Object
    d.ClearSelection2 True
    sk.Select2 False, 0
    Set f = d.FeatureManager.FeatureExtrusion3(True, False, False, 6, 0, L / 1000#, 0, _
        False, False, False, False, 0, 0, False, False, False, False, True, True, True, 0, 0, False)
    If f Is Nothing Then gLog = gLog & d.GetTitle & ": boss failed on " & sk.Name & vbCrLf
End Sub

Sub Cut(d As Object, sk As Object, L#)
    Dim f As Object, tries As Variant, t As Variant
    For Each t In Array(6, 9)        ' mid-plane, then through-all-both
        d.ClearSelection2 True
        sk.Select2 False, 0
        Set f = d.FeatureManager.FeatureCut4(True, False, False, CLng(t), 0, L / 1000#, 0, _
            False, False, False, False, 0, 0, False, False, False, False, False, True, True, True, True, False, _
            0, 0, False, False)
        If Not f Is Nothing Then Exit Sub
    Next
    gLog = gLog & d.GetTitle & ": cut failed on " & sk.Name & vbCrLf
End Sub

Sub SaveDoc(d As Object, f$)
    Dim e&, w&
    d.ForceRebuild3 False
    d.ShowNamedView2 "*Isometric", 7
    d.ViewZoomtofit2
    d.Extension.SaveAs f, 0, 1, Nothing, e, w
    If e <> 0 Then gLog = gLog & "save error " & e & " : " & f & vbCrLf
End Sub

Sub Colour(d As Object, r#, g#, b#, tr#)
    On Error Resume Next
    ' SOLIDWORKS needs a typed Double array here (a Variant Array() puts values in the wrong slots)
    Dim v(8) As Double
    v(0) = r: v(1) = g: v(2) = b: v(3) = 1: v(4) = 1: v(5) = 0.5: v(6) = 0.4: v(7) = tr: v(8) = 0
    d.MaterialPropertyValues = v
    On Error GoTo 0
End Sub

Function MaxD(a#, b#) As Double
    If a > b Then MaxD = a Else MaxD = b
End Function

Function ACos(x#) As Double
    If x >= 1 Then ACos = 0: Exit Function
    ACos = Atn(-x / Sqr(-x * x + 1)) + 2 * Atn(1)
End Function

Function Inv(a#) As Double
    Inv = Tan(a) - a
End Function

Function AddComp(fn$) As Object
    Dim c As Object
    Set c = gAsm.AddComponent5(fn, 0, "", False, "", 0, 0, 0)
    If c Is Nothing Then Err.Raise 1006, , "could not insert " & fn
    Set AddComp = c
End Function

Function SelF(c As Object, nm$, app As Boolean) As Boolean
    Dim f As Object
    Set f = c.FeatureByName(nm)
    If f Is Nothing Then
        gLog = gLog & "missing " & nm & " in " & c.Name2 & vbCrLf
        SelF = False
    Else
        SelF = f.Select2(app, 1)
    End If
End Function

Sub Mate(c1 As Object, n1$, c2 As Object, n2$, mtype&, Optional num# = 1, Optional den# = 1, _
         Optional posOnly As Boolean = False, Optional label$ = "")
    Dim e&, m As Object
    gStep = "mate " & c1.Name2 & "." & n1 & " / " & c2.Name2 & "." & n2
    gAsm.ClearSelection2 True
    If Not SelF(c1, n1, False) Then Exit Sub
    If Not SelF(c2, n2, True) Then Exit Sub
    Set m = gAsm.AddMate5(mtype, 2, False, 0, 0, 0, num, den, 0, 0, 0, posOnly, False, 0, e)
    If (m Is Nothing Or (e <> 1 And e <> 0)) And mtype = 0 And Not posOnly And Right(n1, 4) = "Axis" Then
        ' axis-to-axis: some versions want "concentric" instead of "coincident"
        gAsm.ClearSelection2 True
        SelF c1, n1, False: SelF c2, n2, True
        Set m = gAsm.AddMate5(1, 2, False, 0, 0, 0, num, den, 0, 0, 0, False, False, 0, e)
    End If
    If Not posOnly Then
        If m Is Nothing Or (e <> 1 And e <> 0) Then
            gLog = gLog & "mate failed (" & e & "): " & c1.Name2 & "." & n1 & " / " & c2.Name2 & "." & n2 & vbCrLf
        End If
    End If
    gAsm.ClearSelection2 True
End Sub

Sub Lock3(c As Object, ref As Object)
    Mate c, "FRONT", ref, "FRONT", 0
    Mate c, "TOP", ref, "TOP", 0
    Mate c, "RIGHT", ref, "RIGHT", 0
End Sub

Sub BoxG(d As Object, x0#, x1#, y0#, y1#, z0#, z1#, nm$, Optional isCut As Boolean = False)
    Dim pl$, sk As Object, zm#
    zm = (z0 + z1) / 2
    pl = PlaneAt(d, "FRONT", zm, nm & "_pl")
    SkOpen d, pl: SkRect d, x0, y0, zm, x1, y1, zm
    Set sk = SkClose(d)
    If isCut Then Cut d, sk, Abs(z1 - z0) Else Boss d, sk, Abs(z1 - z0)
End Sub

' design embedded by CAD Studio (empty = read design.txt)
Sub LoadEmbedded(Optional dummy As Long = 0)
End Sub
