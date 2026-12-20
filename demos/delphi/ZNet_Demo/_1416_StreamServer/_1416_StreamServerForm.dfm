object FormStreamServer: TFormStreamServer
  Left = 0
  Top = 0
  Caption = 'ZNet 遥测订阅台 · 服务端（1416）'
  ClientHeight = 840
  ClientWidth = 1120
  Color = 15922165
  Font.Charset = DEFAULT_CHARSET
  Font.Color = 2105376
  Font.Height = -16
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  ParentFont = False
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  Constraints.MinWidth = 900
  Constraints.MinHeight = 740
  PixelsPerInch = 96
  TextHeight = 20
  object FHeader: TPanel
    Left = 0
    Top = 0
    Width = 1120
    Height = 76
    Align = alTop
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FTitle: TLabel
      Left = 24
      Top = 14
      Width = 320
      Height = 34
      Caption = 'ZNet 遥测订阅台'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -29
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FSubTitle: TLabel
      Left = 26
      Top = 48
      Width = 760
      Height = 20
      Caption = '一帧一帧推上来：服务端只计数、量速率，随时可以停掉统计'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -16
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FBadge: TLabel
      Left = 1036
      Top = 26
      Width = 48
      Height = 22
      Anchors = [akTop, akRight]
      Caption = '1416'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 12607488
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
  end
  object FStatus: TPanel
    Left = 0
    Top = 808
    Width = 1120
    Height = 32
    Align = alBottom
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 1
    object FStatusLeft: TLabel
      Left = 16
      Top = 8
      Width = 260
      Height = 18
      Caption = '1416 · 服务端 · 遥测订阅'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FStatusRight: TLabel
      Left = 1004
      Top = 8
      Width = 100
      Height = 18
      Anchors = [akTop, akRight]
      Alignment = taRightJustify
      AutoSize = False
      Caption = '00:00:00'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
  end
  object FCardListenBox: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 178
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alTop
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardListenAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 12607488
      Pen.Color = 12607488
      Shape = stRectangle
    end
    object FCardListenTitle: TLabel
      Left = 20
      Top = 12
      Width = 90
      Height = 22
      Caption = '监听设置'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardListenBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 120
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapHost: TLabel
        Left = 0
        Top = 10
        Width = 56
        Height = 20
        Caption = '主机'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdHost: TEdit
        Left = 56
        Top = 6
        Width = 180
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Text = '127.0.0.1'
      end
      object FCapPort: TLabel
        Left = 256
        Top = 10
        Width = 56
        Height = 20
        Caption = '端口'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdPort: TEdit
        Left = 312
        Top = 6
        Width = 110
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        Text = '10030'
      end
      object FBtnStart: TButton
        Left = 440
        Top = 4
        Width = 132
        Height = 36
        Caption = '开始监听'
        OnClick = BtnStartClick
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 2
      end
      object FBtnStop: TButton
        Left = 584
        Top = 4
        Width = 132
        Height = 36
        Caption = '停止监听'
        OnClick = BtnStopClick
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 3
        Enabled = False
      end
      object FDot: TShape
        Left = 0
        Top = 60
        Width = 12
        Height = 12
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stCircle
      end
      object FState: TLabel
        Left = 20
        Top = 56
        Width = 120
        Height = 20
        Caption = '未启动'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FChkPause: TCheckBox
        Left = 150
        Top = 54
        Width = 110
        Height = 24
        Caption = '暂停统计'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 4
      end
      object FHint: TLabel
        Left = 0
        Top = 88
        Width = 1052
        Height = 20
        AutoSize = False
        Caption = '启动后请打开 1417 客户端；客户端每帧都不等回执，这里只负责收。'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardStatBox: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 132
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alTop
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardStatAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardStatTitle: TLabel
      Left = 20
      Top = 12
      Width = 90
      Height = 22
      Caption = '本次会话累计'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardStatBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 74
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapS1: TLabel
        Left = 0
        Top = 6
        Width = 140
        Height = 20
        Caption = '收到帧数'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValS1: TLabel
        Left = 0
        Top = 26
        Width = 200
        Height = 44
        Caption = '0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -35
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapS2: TLabel
        Left = 270
        Top = 6
        Width = 140
        Height = 20
        Caption = '上行字节'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValS2: TLabel
        Left = 270
        Top = 26
        Width = 200
        Height = 44
        Caption = '0 B'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -35
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapS3: TLabel
        Left = 540
        Top = 6
        Width = 140
        Height = 20
        Caption = '当前速率'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValS3: TLabel
        Left = 540
        Top = 26
        Width = 200
        Height = 44
        Caption = '0 帧/秒'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -35
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapS4: TLabel
        Left = 810
        Top = 6
        Width = 140
        Height = 20
        Caption = '丢帧/未计'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValS4: TLabel
        Left = 810
        Top = 26
        Width = 200
        Height = 44
        Caption = '0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -35
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardValsBox: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 168
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alTop
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardValsAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardValsTitle: TLabel
      Left = 20
      Top = 12
      Width = 90
      Height = 22
      Caption = '最近一帧的读数'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardValsBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 110
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapT: TLabel
        Left = 0
        Top = 6
        Width = 140
        Height = 20
        Caption = '温度 ℃'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValT: TLabel
        Left = 0
        Top = 26
        Width = 180
        Height = 44
        Caption = '—'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapP: TLabel
        Left = 200
        Top = 6
        Width = 140
        Height = 20
        Caption = '压力 kPa'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValP: TLabel
        Left = 200
        Top = 26
        Width = 180
        Height = 44
        Caption = '—'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapF: TLabel
        Left = 400
        Top = 6
        Width = 140
        Height = 20
        Caption = '流量 L/min'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValF: TLabel
        Left = 400
        Top = 26
        Width = 180
        Height = 44
        Caption = '—'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapSeq: TLabel
        Left = 0
        Top = 78
        Width = 1052
        Height = 20
        AutoSize = False
        Caption = '还没有收到任何一帧'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardLogBox: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 320
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alClient
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardLogAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 12607488
      Pen.Color = 12607488
      Shape = stRectangle
    end
    object FCardLogTitle: TLabel
      Left = 20
      Top = 12
      Width = 90
      Height = 22
      Caption = '服务日志'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardLogBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 262
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FMemo: TMemo
        Left = 0
        Top = 0
        Width = 1052
        Height = 300
        Align = alClient
        BorderStyle = bsNone
        Color = 16579836
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -15
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        ReadOnly = True
        ScrollBars = ssBoth
        TabOrder = 0
        WordWrap = False
      end
    end
  end
end
