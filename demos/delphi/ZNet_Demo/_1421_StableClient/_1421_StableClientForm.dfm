object FormStableClient: TFormStableClient
  ClientHeight = 780
  ClientWidth = 1120
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnResize = FormResize
  PixelsPerInch = 96
  object FHeader: TPanel
    Left = 0
    Top = 0
    Width = 1120
    Height = 76
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    object FTitle: TLabel
      Left = 24
      Top = 14
      Width = 460
      Height = 34
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = 'ZNet 断线保持台'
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
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '一层稳定会话包住物理连接，断线由它在后台接回去'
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
      Width = 60
      Height = 22
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '1421'
      Font.Color = 12607488
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
  end
  object FCardConnBox: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 178
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardConnAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 12607488
      Pen.Color = 12607488
      Shape = stRectangle
    end
    object FCardConnTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '连接（稳定层）'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardConnBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 136
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCapHost: TLabel
        Left = 0
        Top = 10
        Width = 40
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '主机'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdHost: TEdit
        Left = 44
        Top = 6
        Width = 190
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
        Left = 254
        Top = 10
        Width = 40
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '端口'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdPort: TEdit
        Text = '10050'
        Left = 298
        Top = 6
        Width = 100
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FBtnConn: TButton
        Left = 416
        Top = 4
        Width = 130
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '连接'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        OnClick = BtnConnClick
      end
      object FBtnDisc: TButton
        Left = 556
        Top = 4
        Width = 130
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '断开'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        OnClick = BtnDiscClick
        Enabled = False
      end
      object FDot: TShape
        Left = 2
        Top = 60
        Width = 12
        Height = 12
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stCircle
      end
      object FState: TLabel
        Left = 22
        Top = 56
        Width = 460
        Height = 22
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '未连接'
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FHint: TLabel
        Left = 22
        Top = 86
        Width = 1052
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '连接成功后会自动开始心跳；点“模拟断线”只掐物理连接，稳定层应当自己接回来。'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardBeatBox: TPanel
    Left = 16
    Top = 278
    Width = 1088
    Height = 262
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardBeatAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardBeatTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '心跳与断线'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardBeatBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 220
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FBtnPing: TButton
        Left = 0
        Top = 4
        Width = 130
        Height = 38
        Font.Charset = DEFAULT_CHARSET
        Caption = '开始心跳'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        OnClick = BtnPingClick
      end
      object FBtnHoldPing: TButton
        Left = 140
        Top = 4
        Width = 130
        Height = 38
        Font.Charset = DEFAULT_CHARSET
        Caption = '停止心跳'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        OnClick = BtnHoldPingClick
      end
      object FBtnCut: TButton
        Left = 290
        Top = 4
        Width = 130
        Height = 38
        Font.Charset = DEFAULT_CHARSET
        Caption = '模拟断线'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        OnClick = BtnCutClick
      end
      object FDotBeat: TShape
        Left = 442
        Top = 16
        Width = 12
        Height = 12
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stCircle
      end
      object FBeatState: TLabel
        Left = 462
        Top = 12
        Width = 420
        Height = 22
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '心跳未开始'
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapS1: TLabel
        Left = 0
        Top = 58
        Width = 150
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '已发心跳'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValS1: TLabel
        Left = 0
        Top = 78
        Width = 180
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '0'
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapS2: TLabel
        Left = 210
        Top = 58
        Width = 150
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '已收回声'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValS2: TLabel
        Left = 210
        Top = 78
        Width = 180
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '0'
        Font.Color = 4168260
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapS3: TLabel
        Left = 420
        Top = 58
        Width = 180
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '断线 / 已接回'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValS3: TLabel
        Left = 420
        Top = 78
        Width = 220
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '0 / 0'
        Font.Color = 32976
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapLast: TLabel
        Left = 0
        Top = 120
        Width = 1052
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '最近一条：－'
        Font.Color = 5921370
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
        AutoSize = False
      end
      object FCapToken: TLabel
        Left = 0
        Top = 146
        Width = 1052
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '稳定会话 token：－（断线重连后应保持不变）'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
        AutoSize = False
      end
    end
  end
  object FCardLogBox: TPanel
    Left = 16
    Top = 552
    Width = 1088
    Height = 180
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardLogAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardLogTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '交互日志'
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
      Height = 138
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FMemo: TMemo
        Left = 0
        Top = 0
        Width = 1052
        Height = 138
        Font.Charset = DEFAULT_CHARSET
        BorderStyle = bsNone
        Color = 16579836
        Font.Color = 2105376
        Font.Height = -15
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        ReadOnly = True
        ScrollBars = ssVertical
        TabOrder = 0
        WordWrap = True
      end
    end
  end
  object FStatus: TPanel
    Left = 0
    Top = 748
    Width = 1120
    Height = 32
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    object FStatusLeft: TLabel
      Left = 16
      Top = 8
      Width = 520
      Height = 18
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '1421 · 客户端 · 稳定会话心跳'
      Font.Color = 9211020
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FStatusRight: TLabel
      Left = 904
      Top = 8
      Width = 200
      Height = 18
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = ''''''
      Font.Color = 9211020
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
  end
end

