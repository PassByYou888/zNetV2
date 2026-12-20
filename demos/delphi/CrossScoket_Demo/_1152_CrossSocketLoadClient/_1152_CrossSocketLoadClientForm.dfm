object FormLoad: TFormLoad
  Left = 0
  Top = 0
  Caption = 'CrossSocket 1152 - Load Client'
  ClientHeight = 780
  ClientWidth = 1300
  Color = 16316149
  Constraints.MinHeight = 640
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
    Top = 590
    Width = 1300
    Height = 190
    Align = alBottom
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 3
    object lblLogCap: TLabel
      Left = 0
      Top = 0
      Width = 1300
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
      Width = 1300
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
    Width = 1300
    Height = 92
    Align = alTop
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 0
    object lblTitle: TLabel
      Left = 20
      Top = 8
      Width = 1260
      Height = 30
      AutoSize = False
      Caption = 'CrossSocket 1152 - Load Client'
      EllipsisPosition = epEndEllipsis
      Font.Height = -27
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblSubtitle: TLabel
      Left = 20
      Top = 44
      Width = 1260
      Height = 20
      AutoSize = False
      Caption = 
        'Client only: ramps up to the target count against 1151, one payload' +
        ' in flight per link. On a loopback address with no peer it hosts a' +
        ' small echo listener itself.'
      EllipsisPosition = epEndEllipsis
      Font.Color = 6316128
      ParentFont = False
    end
    object lblHint: TLabel
      Left = 20
      Top = 64
      Width = 1260
      Height = 20
      AutoSize = False
      Caption = 
        'Path: fill server / port / target / payload -> Start -> watch the ' +
        'curve and the counters -> Stop and disconnect.'
      EllipsisPosition = epEndEllipsis
      Font.Color = 8421504
      ParentFont = False
    end
  end
  object pnlParams: TPanel
    Left = 0
    Top = 92
    Width = 1300
    Height = 58
    Align = alTop
    BevelOuter = bvNone
    Color = 15921133
    ParentBackground = False
    TabOrder = 1
    object lblHost: TLabel
      Left = 16
      Top = 19
      Width = 50
      Height = 20
      Caption = 'Server'
    end
    object lblPort: TLabel
      Left = 200
      Top = 19
      Width = 34
      Height = 20
      Caption = 'Port'
    end
    object lblTarget: TLabel
      Left = 326
      Top = 19
      Width = 46
      Height = 20
      Caption = 'Target'
    end
    object lblPayload: TLabel
      Left = 472
      Top = 19
      Width = 44
      Height = 20
      Caption = 'Bytes'
    end
    object lblSrc: TLabel
      Left = 592
      Top = 19
      Width = 50
      Height = 20
      Caption = 'Source'
    end
    object lblSpan: TLabel
      Left = 756
      Top = 19
      Width = 44
      Height = 20
      Caption = 'Count'
    end
    object lblState: TLabel
      Left = 1152
      Top = 19
      Width = 44
      Height = 20
      Caption = 'Idle'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object edHost: TEdit
      Left = 76
      Top = 13
      Width = 100
      Height = 27
      TabOrder = 0
      Text = '127.0.0.1'
    end
    object edPort: TEdit
      Left = 244
      Top = 13
      Width = 70
      Height = 27
      MaxLength = 5
      NumbersOnly = True
      TabOrder = 1
      Text = '9400'
    end
    object edTarget: TEdit
      Left = 376
      Top = 13
      Width = 84
      Height = 27
      MaxLength = 6
      NumbersOnly = True
      TabOrder = 2
      Text = '20000'
    end
    object edPayload: TEdit
      Left = 518
      Top = 13
      Width = 60
      Height = 27
      MaxLength = 5
      NumbersOnly = True
      TabOrder = 3
      Text = '64'
    end
    object edSrc: TEdit
      Left = 646
      Top = 13
      Width = 96
      Height = 27
      TabOrder = 4
    end
    object edSpan: TEdit
      Left = 802
      Top = 13
      Width = 50
      Height = 27
      MaxLength = 3
      NumbersOnly = True
      TabOrder = 5
      Text = '1'
    end
    object btnStart: TButton
      Left = 884
      Top = 10
      Width = 104
      Height = 36
      Caption = 'Start'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 6
      OnClick = btnStartClick
    end
    object btnStop: TButton
      Left = 996
      Top = 10
      Width = 122
      Height = 36
      Caption = 'Stop and close'
      Enabled = False
      TabOrder = 7
      OnClick = btnStopClick
    end
    object shpState: TShape
      Left = 1132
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
    Width = 1300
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
      Width = 215
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 0
      object lblCap1: TLabel
        Left = 16
        Top = 12
        Width = 182
        Height = 20
        AutoSize = False
        Caption = 'Alive'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal1: TLabel
        Left = 16
        Top = 38
        Width = 182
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
      Left = 217
      Top = 1
      Width = 215
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 1
      object lblCap2: TLabel
        Left = 16
        Top = 12
        Width = 182
        Height = 20
        AutoSize = False
        Caption = 'Peak'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal2: TLabel
        Left = 16
        Top = 38
        Width = 182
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
      Left = 433
      Top = 1
      Width = 215
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 2
      object lblCap3: TLabel
        Left = 16
        Top = 12
        Width = 182
        Height = 20
        AutoSize = False
        Caption = 'Connecting'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal3: TLabel
        Left = 16
        Top = 38
        Width = 182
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
      Left = 649
      Top = 1
      Width = 215
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 3
      object lblCap4: TLabel
        Left = 16
        Top = 12
        Width = 182
        Height = 20
        AutoSize = False
        Caption = 'Failed'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal4: TLabel
        Left = 16
        Top = 38
        Width = 182
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell5: TPanel
      Left = 865
      Top = 1
      Width = 215
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 4
      object lblCap5: TLabel
        Left = 16
        Top = 12
        Width = 182
        Height = 20
        AutoSize = False
        Caption = 'msg/s'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal5: TLabel
        Left = 16
        Top = 38
        Width = 182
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
      Left = 1081
      Top = 1
      Width = 218
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 5
      object lblCap6: TLabel
        Left = 16
        Top = 12
        Width = 185
        Height = 20
        AutoSize = False
        Caption = 'Round trip us'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal6: TLabel
        Left = 16
        Top = 38
        Width = 185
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
    Width = 1300
    Height = 344
    Align = alClient
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 4
    object lblChartCap: TLabel
      Left = 14
      Top = 8
      Width = 1272
      Height = 20
      Align = alTop
      Caption = '   Connected sockets over time (250 ms sample, dotted line = target)'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object pbChart: TPaintBox
      Left = 0
      Top = 32
      Width = 1300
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
