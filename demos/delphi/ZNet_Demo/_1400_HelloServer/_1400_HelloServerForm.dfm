object FormHelloServer: TFormHelloServer
  Left = 0
  Top = 0
  Caption = 'ZNet 命令实验台 · 服务端（1400）'
  ClientHeight = 760
  ClientWidth = 1120
  Color = 15922165
  Constraints.MinHeight = 600
  Constraints.MinWidth = 900
  Font.Charset = DEFAULT_CHARSET
  Font.Color = 2105376
  Font.Height = -12
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  OldCreateOrder = False
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnResize = FormResize
  PixelsPerInch = 96
  TextHeight = 16
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 1120
    Height = 76
    Align = alTop
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    TabOrder = 0
    object lblTitle: TLabel
      Left = 24
      Top = 10
      Width = 300
      Height = 34
      AutoSize = False
      Caption = 'ZNet 命令实验台'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -24
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblSub: TLabel
      Left = 26
      Top = 46
      Width = 520
      Height = 20
      AutoSize = False
      Caption = '演示 ZNet 六种命令类型 · 服务端'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
    end
    object lblBadge: TLabel
      Left = 1036
      Top = 26
      Width = 60
      Height = 22
      Anchors = [akTop, akRight]
      AutoSize = False
      Alignment = taRightJustify
      Caption = '1400'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 12607488
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
  end
  object pnlListen: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 156
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 0
    Align = alTop
    AlignWithMargins = True
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    TabOrder = 1
    object pnlListenAccent: TPanel
      Left = 0
      Top = 0
      Width = 4
      Height = 156
      Align = alLeft
      BevelOuter = bvNone
      Caption = ''
      Color = 12607488
      ParentBackground = False
      TabOrder = 0
    end
    object lblListenTitle: TLabel
      Left = 20
      Top = 10
      Width = 300
      Height = 20
      AutoSize = False
      Caption = '监听设置'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblHostCap: TLabel
      Left = 20
      Top = 38
      Width = 60
      Height = 18
      AutoSize = False
      Caption = '主机'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
    end
    object edHost: TEdit
      Left = 20
      Top = 58
      Width = 190
      Height = 30
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -16
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      TabOrder = 1
      Text = '127.0.0.1'
    end
    object lblPortCap: TLabel
      Left = 226
      Top = 38
      Width = 60
      Height = 18
      AutoSize = False
      Caption = '端口'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
    end
    object edPort: TEdit
      Left = 226
      Top = 58
      Width = 90
      Height = 30
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -16
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      TabOrder = 2
      Text = '9820'
    end
    object btnStart: TButton
      Left = 336
      Top = 54
      Width = 130
      Height = 36
      Caption = '开始监听'
      Default = True
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      TabOrder = 3
      OnClick = btnStartClick
    end
    object btnStop: TButton
      Left = 478
      Top = 54
      Width = 130
      Height = 36
      Caption = '停止监听'
      Enabled = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      TabOrder = 4
      OnClick = btnStopClick
    end
    object shpDot: TShape
      Left = 20
      Top = 102
      Width = 12
      Height = 12
      Brush.Color = 11843774
      Pen.Color = 11843774
      Shape = stCircle
    end
    object lblState: TLabel
      Left = 40
      Top = 98
      Width = 320
      Height = 22
      AutoSize = False
      Caption = '未启动'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblHint: TLabel
      Left = 20
      Top = 124
      Width = 1000
      Height = 20
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Caption = '启动后请打开 1401 客户端连接本端口；六种命令均已注册。'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
    end
  end
  object pnlCount: TPanel
    Left = 16
    Top = 256
    Width = 1088
    Height = 124
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 0
    Align = alTop
    AlignWithMargins = True
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    TabOrder = 2
    object pnlCountAccent: TPanel
      Left = 0
      Top = 0
      Width = 4
      Height = 124
      Align = alLeft
      BevelOuter = bvNone
      Caption = ''
      Color = 4168260
      ParentBackground = False
      TabOrder = 0
    end
    object lblCountTitle: TLabel
      Left = 20
      Top = 10
      Width = 300
      Height = 20
      AutoSize = False
      Caption = '实时计数'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object pnlCell1: TPanel
      Left = 4
      Top = 0
      Width = 260
      Height = 124
      Align = alLeft
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      TabOrder = 1
      object lblCapOnl: TLabel
        Left = 20
        Top = 40
        Width = 200
        Height = 18
        AutoSize = False
        Caption = '在线连接'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object lblValOnl: TLabel
        Left = 20
        Top = 60
        Width = 220
        Height = 40
        AutoSize = False
        Caption = '0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell2: TPanel
      Left = 264
      Top = 0
      Width = 260
      Height = 124
      Align = alLeft
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      TabOrder = 2
      object lblCapCmd: TLabel
        Left = 20
        Top = 40
        Width = 200
        Height = 18
        AutoSize = False
        Caption = '收到命令'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object lblValCmd: TLabel
        Left = 20
        Top = 60
        Width = 220
        Height = 40
        AutoSize = False
        Caption = '0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell3: TPanel
      Left = 524
      Top = 0
      Width = 260
      Height = 124
      Align = alLeft
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      TabOrder = 3
      object lblCapIn: TLabel
        Left = 20
        Top = 40
        Width = 200
        Height = 18
        AutoSize = False
        Caption = '上行字节'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object lblValIn: TLabel
        Left = 20
        Top = 60
        Width = 220
        Height = 40
        AutoSize = False
        Caption = '0 B'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell4: TPanel
      Left = 784
      Top = 0
      Width = 260
      Height = 124
      Align = alLeft
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      TabOrder = 4
      object lblCapOut: TLabel
        Left = 20
        Top = 40
        Width = 200
        Height = 18
        AutoSize = False
        Caption = '下行字节'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object lblValOut: TLabel
        Left = 20
        Top = 60
        Width = 220
        Height = 40
        AutoSize = False
        Caption = '0 B'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
  end
  object pnlLog: TPanel
    Left = 16
    Top = 392
    Width = 1088
    Height = 324
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alClient
    AlignWithMargins = True
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    TabOrder = 3
    object pnlLogAccent: TPanel
      Left = 0
      Top = 0
      Width = 4
      Height = 324
      Align = alLeft
      BevelOuter = bvNone
      Caption = ''
      Color = 32976
      ParentBackground = False
      TabOrder = 0
    end
    object lblLogTitle: TLabel
      Left = 20
      Top = 10
      Width = 300
      Height = 20
      AutoSize = False
      Caption = '服务日志'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object mmoLog: TMemo
      Left = 20
      Top = 36
      Width = 1052
      Height = 276
      Margins.Left = 20
      Margins.Top = 36
      Margins.Right = 16
      Margins.Bottom = 12
      Align = alClient
      AlignWithMargins = True
      BorderStyle = bsNone
      Color = 16777215
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -13
      Font.Name = 'Consolas'
      Font.Style = []
      ParentFont = False
      ReadOnly = True
      ScrollBars = ssVertical
      TabOrder = 1
      WantReturns = False
    end
  end
  object pnlStatus: TPanel
    Left = 0
    Top = 728
    Width = 1120
    Height = 32
    Align = alBottom
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    TabOrder = 4
    object lblStatusLeft: TLabel
      Left = 16
      Top = 8
      Width = 520
      Height = 18
      AutoSize = False
      Caption = '1400 · 服务端 · ZNet over CrossSocket'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -11
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
    end
    object lblStatusRight: TLabel
      Left = 904
      Top = 8
      Width = 200
      Height = 18
      Anchors = [akTop, akRight]
      AutoSize = False
      Alignment = taRightJustify
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -11
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
    end
  end
  object tmrUi: TTimer
    Interval = 30
    OnTimer = tmrUiTimer
    Left = 8
    Top = 8
  end
end