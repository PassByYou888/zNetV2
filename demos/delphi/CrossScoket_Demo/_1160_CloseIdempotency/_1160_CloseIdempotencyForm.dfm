object FormCloseIdem: TFormCloseIdem
  Left = 0
  Top = 0
  Caption = 'CrossSocket 1160 - Close idempotency'
  ClientHeight = 820
  ClientWidth = 1280
  Color = 16316149
  Constraints.MinHeight = 700
  Constraints.MinWidth = 1180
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
    Top = 640
    Width = 1280
    Height = 180
    Align = alBottom
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 3
    object lblLogCap: TLabel
      Left = 0
      Top = 0
      Width = 1280
      Height = 28
      Align = alTop
      Caption = '   Run log'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object mmoLog: TMemo
      Left = 0
      Top = 28
      Width = 1280
      Height = 152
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
    Width = 1280
    Height = 92
    Align = alTop
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 0
    object lblTitle: TLabel
      Left = 20
      Top = 8
      Width = 1240
      Height = 34
      AutoSize = False
      Caption = 'CrossSocket 1160 - Close idempotency'
      EllipsisPosition = epEndEllipsis
      Font.Height = -27
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblSubtitle: TLabel
      Left = 20
      Top = 44
      Width = 1240
      Height = 20
      AutoSize = False
      Caption = 
        'Close the same idle batch twice: the first close must be bounded, ' +
        'the second must return at once, and the live connection objects must reach zero.'
      EllipsisPosition = epEndEllipsis
      Font.Color = 6316128
      ParentFont = False
    end
    object lblHint: TLabel
      Left = 20
      Top = 64
      Width = 1240
      Height = 20
      AutoSize = False
      Caption = 
        'Path: set connections / cycles / hold seconds -> Start -> read first ' +
        'and second close ms per round -> the verdict names the failing path.'
      EllipsisPosition = epEndEllipsis
      Font.Color = 8421504
      ParentFont = False
    end
  end
  object pnlParams: TPanel
    Left = 0
    Top = 92
    Width = 1280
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
      Left = 200
      Top = 19
      Width = 48
      Height = 20
      Caption = 'Cycles'
    end
    object lblHold: TLabel
      Left = 324
      Top = 19
      Width = 60
      Height = 20
      Caption = 'Hold sec'
    end
    object lblPort: TLabel
      Left = 462
      Top = 19
      Width = 34
      Height = 20
      Caption = 'Port'
    end
    object lblState: TLabel
      Left = 926
      Top = 19
      Width = 330
      Height = 20
      AutoSize = False
      Caption = 'Idle'
      EllipsisPosition = epEndEllipsis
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
      Text = '200'
    end
    object edCycles: TEdit
      Left = 250
      Top = 13
      Width = 56
      Height = 27
      MaxLength = 2
      NumbersOnly = True
      TabOrder = 1
      Text = '3'
    end
    object edHold: TEdit
      Left = 388
      Top = 13
      Width = 52
      Height = 27
      MaxLength = 3
      NumbersOnly = True
      TabOrder = 2
      Text = '2'
    end
    object edPort: TEdit
      Left = 502
      Top = 13
      Width = 76
      Height = 27
      MaxLength = 5
      NumbersOnly = True
      TabOrder = 3
      Text = '9960'
    end
    object btnStart: TButton
      Left = 600
      Top = 10
      Width = 96
      Height = 36
      Caption = 'Start'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 4
      OnClick = btnStartClick
    end
    object btnStop: TButton
      Left = 704
      Top = 10
      Width = 92
      Height = 36
      Caption = 'Stop'
      Enabled = False
      TabOrder = 5
      OnClick = btnStopClick
    end
    object btnClear: TButton
      Left = 804
      Top = 10
      Width = 104
      Height = 36
      Caption = 'Clear log'
      TabOrder = 6
      OnClick = btnClearClick
    end
  end
  object grdStats: TGridPanel
    Left = 0
    Top = 150
    Width = 1280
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
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 0
      object lblCap1: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'Cycle'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal1: TLabel
        Left = 16
        Top = 38
        Width = 180
        Height = 32
        AutoSize = False
        Caption = '0 / 0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell2: TPanel
      Left = 214
      Top = 1
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 1
      object lblCap2: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'Peak alive'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal2: TLabel
        Left = 16
        Top = 38
        Width = 180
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
      Left = 427
      Top = 1
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 2
      object lblCap3: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'First close ms'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal3: TLabel
        Left = 16
        Top = 38
        Width = 180
        Height = 32
        AutoSize = False
        Caption = '-'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell4: TPanel
      Left = 640
      Top = 1
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 3
      object lblCap4: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'Second close ms'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal4: TLabel
        Left = 16
        Top = 38
        Width = 180
        Height = 32
        AutoSize = False
        Caption = '-'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell5: TPanel
      Left = 853
      Top = 1
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 4
      object lblCap5: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'Live conn objects'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal5: TLabel
        Left = 16
        Top = 38
        Width = 180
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
      Left = 1066
      Top = 1
      Width = 213
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 5
      object lblCap6: TLabel
        Left = 16
        Top = 12
        Width = 181
        Height = 20
        AutoSize = False
        Caption = 'Handle delta'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal6: TLabel
        Left = 16
        Top = 38
        Width = 181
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
    Width = 1280
    Height = 394
    Align = alClient
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 4
    object lblChartCap: TLabel
      Left = 14
      Top = 8
      Width = 1252
      Height = 20
      Align = alTop
      Caption = 
        '   Live connection objects inside the engine (50 ms sample); after each close the line must sit on zero'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object pbChart: TPaintBox
      Left = 0
      Top = 32
      Width = 1280
      Height = 362
      Align = alClient
      OnPaint = pbChartPaint
    end
  end
  object tmrRefresh: TTimer
    Interval = 50
    OnTimer = tmrRefreshTimer
    Left = 8
    Top = 8
  end
end
