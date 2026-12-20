object FormHandleLeak: TFormHandleLeak
  Left = 0
  Top = 0
  Caption = 'CrossSocket 1157 - Handle leak'
  ClientHeight = 780
  ClientWidth = 1180
  Color = 16316149
  Constraints.MinHeight = 640
  Constraints.MinWidth = 1100
  DoubleBuffered = True
  Font.Charset = DEFAULT_CHARSET
  Font.Color = 2105376
  Font.Height = -16
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  Position = poScreenCenter
  Scaled = False
  OnClose = FormClose
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnShow = FormShow
  TextHeight = 21
  object pnlLog: TPanel
    Left = 0
    Top = 590
    Width = 1180
    Height = 190
    Align = alBottom
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 3
    object lblLogCap: TLabel
      Left = 0
      Top = 0
      Width = 1180
      Height = 28
      Align = alTop
      Caption = '   Run log'
      Font.Height = -16
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object mmoLog: TMemo
      Left = 0
      Top = 28
      Width = 1180
      Height = 162
      Align = alClient
      BorderStyle = bsNone
      Color = 16579836
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -16
      Font.Name = 'Consolas'
      Font.Style = []
      ParentFont = False
      ReadOnly = True
      ScrollBars = ssVertical
      TabOrder = 0
      WordWrap = True
    end
  end
  object pnlHead: TPanel
    Left = 0
    Top = 0
    Width = 1180
    Height = 92
    Align = alTop
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 0
    object lblTitle: TLabel
      Left = 20
      Top = 8
      Width = 1140
      Height = 30
      AutoSize = False
      Caption = 'CrossSocket 1157 - Handle leak'
      EllipsisPosition = epEndEllipsis
      Font.Height = -27
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblSubtitle: TLabel
      Left = 20
      Top = 44
      Width = 1140
      Height = 20
      AutoSize = False
      Caption = 
        'Connect, hold, drop, repeat: every saw tooth bottom must land on the' +
        ' same baseline. Bottoms creeping up mean a leak.'
      EllipsisPosition = epEndEllipsis
      Font.Color = 6316128
      ParentFont = False
    end
    object lblHint: TLabel
      Left = 20
      Top = 64
      Width = 1140
      Height = 20
      AutoSize = False
      Caption = 
        'Path: set connections / cycles / hold seconds / port -> Start regre' +
        'ssion -> compare the bottoms of the saw teeth -> Stop.'
      EllipsisPosition = epEndEllipsis
      Font.Color = 8421504
      ParentFont = False
    end
  end
  object pnlParams: TPanel
    Left = 0
    Top = 92
    Width = 1180
    Height = 58
    Align = alTop
    BevelOuter = bvNone
    Color = 15921133
    ParentBackground = False
    TabOrder = 1
    object lblConns: TLabel
      Left = 20
      Top = 19
      Width = 62
      Height = 20
      Caption = 'Conns'
    end
    object lblCycles: TLabel
      Left = 198
      Top = 19
      Width = 48
      Height = 20
      Caption = 'Cycles'
    end
    object lblHold: TLabel
      Left = 322
      Top = 19
      Width = 78
      Height = 20
      Caption = 'Hold sec'
    end
    object lblPort: TLabel
      Left = 474
      Top = 19
      Width = 34
      Height = 20
      Caption = 'Port'
    end
    object lblState: TLabel
      Left = 1000
      Top = 19
      Width = 44
      Height = 20
      Caption = 'Idle'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object edConns: TEdit
      Left = 88
      Top = 13
      Width = 84
      Height = 27
      MaxLength = 5
      NumbersOnly = True
      TabOrder = 0
      Text = '2000'
    end
    object edCycles: TEdit
      Left = 248
      Top = 13
      Width = 56
      Height = 27
      MaxLength = 2
      NumbersOnly = True
      TabOrder = 1
      Text = '6'
    end
    object edHold: TEdit
      Left = 410
      Top = 13
      Width = 52
      Height = 27
      MaxLength = 3
      NumbersOnly = True
      TabOrder = 2
      Text = '3'
    end
    object edPort: TEdit
      Left = 518
      Top = 13
      Width = 76
      Height = 27
      MaxLength = 5
      NumbersOnly = True
      TabOrder = 3
      Text = '9820'
    end
    object btnStart: TButton
      Left = 608
      Top = 10
      Width = 152
      Height = 36
      Caption = 'Start regression'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 4
      OnClick = btnStartClick
    end
    object btnStop: TButton
      Left = 768
      Top = 10
      Width = 92
      Height = 36
      Caption = 'Stop'
      Enabled = False
      TabOrder = 5
      OnClick = btnStopClick
    end
    object btnClear: TButton
      Left = 868
      Top = 10
      Width = 104
      Height = 36
      Caption = 'Clear log'
      TabOrder = 6
      OnClick = btnClearClick
    end
    object shpState: TShape
      Left = 980
      Top = 23
      Width = 12
      Height = 12
      Brush.Color = 12500670
      Pen.Style = psClear
      Shape = stCircle
    end
  end
  object grdStats: TGridPanel
    Left = 0
    Top = 150
    Width = 1180
    Height = 96
    Align = alTop
    BevelOuter = bvNone
    Color = clWhite
    ColumnCollection = <
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end>
    ControlCollection = <
      item
        Column = 0
        Control = pnlCell1
        Row = 0
      end
      item
        Column = 1
        Control = pnlCell2
        Row = 0
      end
      item
        Column = 2
        Control = pnlCell3
        Row = 0
      end
      item
        Column = 3
        Control = pnlCell4
        Row = 0
      end
      item
        Column = 4
        Control = pnlCell5
        Row = 0
      end
      item
        Column = 5
        Control = pnlCell6
        Row = 0
      end>
    ParentBackground = False
    RowCollection = <
      item
        Value = 100.000000000000000000
      end>
    TabOrder = 2
    object pnlCell1: TPanel
      Left = 1
      Top = 1
      Width = 195
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 0
      object lblCap1: TLabel
        Left = 16
        Top = 12
        Width = 162
        Height = 20
        AutoSize = False
        Caption = 'Handles now'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal1: TLabel
        Left = 16
        Top = 38
        Width = 162
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell2: TPanel
      Left = 197
      Top = 1
      Width = 195
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 1
      object lblCap2: TLabel
        Left = 16
        Top = 12
        Width = 162
        Height = 20
        AutoSize = False
        Caption = 'Baseline'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal2: TLabel
        Left = 16
        Top = 38
        Width = 162
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell3: TPanel
      Left = 393
      Top = 1
      Width = 195
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 2
      object lblCap3: TLabel
        Left = 16
        Top = 12
        Width = 162
        Height = 20
        AutoSize = False
        Caption = 'Delta'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal3: TLabel
        Left = 16
        Top = 38
        Width = 162
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell4: TPanel
      Left = 589
      Top = 1
      Width = 195
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 3
      object lblCap4: TLabel
        Left = 16
        Top = 12
        Width = 162
        Height = 20
        AutoSize = False
        Caption = 'Cycle'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal4: TLabel
        Left = 16
        Top = 38
        Width = 162
        Height = 32
        AutoSize = False
        Caption = '0 / 0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell5: TPanel
      Left = 785
      Top = 1
      Width = 195
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 4
      object lblCap5: TLabel
        Left = 16
        Top = 12
        Width = 162
        Height = 20
        AutoSize = False
        Caption = 'Peak alive'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal5: TLabel
        Left = 16
        Top = 38
        Width = 162
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell6: TPanel
      Left = 981
      Top = 1
      Width = 198
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 5
      object lblCap6: TLabel
        Left = 16
        Top = 12
        Width = 165
        Height = 20
        AutoSize = False
        Caption = 'Working set MB'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal6: TLabel
        Left = 16
        Top = 38
        Width = 165
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
  end
  object pnlChart: TPanel
    Left = 0
    Top = 246
    Width = 1180
    Height = 344
    Align = alClient
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 4
    object lblChartCap: TLabel
      Left = 14
      Top = 8
      Width = 1152
      Height = 20
      Align = alTop
      Caption = 
        '   Process handles over time (250 ms sample; saw tooth bottoms must' +
        ' line up)'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object pbChart: TPaintBox
      Left = 0
      Top = 32
      Width = 1180
      Height = 312
      Align = alClient
      OnPaint = pbChartPaint
    end
  end
  object tmrRefresh: TTimer
    Interval = 250
    OnTimer = tmrRefreshTimer
    Left = 8
    Top = 8
  end
end
