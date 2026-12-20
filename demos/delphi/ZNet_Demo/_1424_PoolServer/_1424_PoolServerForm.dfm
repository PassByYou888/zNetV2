object FormPoolServer: TFormPoolServer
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
      Caption = 'C4 服务池'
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
      Width = 820
      Height = 20
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '一个物理端口上挂三个同名服务实例：客户端声明一次依赖，C4 把三个后端都连上'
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
      Caption = '1424'
      Font.Color = 12607488
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
  end
  object FCardListenBox: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 152
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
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
      Width = 40
      Height = 20
      Caption = 'C4 物理服务'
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
      Height = 110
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
        Text = '10070'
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
      object FBtnStart: TButton
        Left = 416
        Top = 4
        Width = 170
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '启动并铺 3 个实例'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        OnClick = BtnStartClick
      end
      object FBtnStop: TButton
        Left = 596
        Top = 4
        Width = 130
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '停止服务'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        OnClick = BtnStopClick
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
        Width = 520
        Height = 22
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '未启动'
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FHint: TLabel
        Left = 22
        Top = 82
        Width = 1052
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '三个实例共用同一个监听端口和同一份服务目录条目，区别只在各自的工作量计数上。'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardPoolBox: TPanel
    Left = 16
    Top = 252
    Width = 1088
    Height = 192
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardPoolAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardPoolTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '池里的三个工位'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardPoolBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 150
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCapPool: TLabel
        Left = 0
        Top = 8
        Width = 520
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '依赖条目 DemoWorker@name=W1 … W3'
        Font.Color = 5921370
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValPool: TLabel
        Left = 640
        Top = 2
        Width = 80
        Height = 30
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
      object FBtnFanout: TButton
        Left = 780
        Top = 4
        Width = 130
        Height = 34
        Font.Charset = DEFAULT_CHARSET
        Caption = '再铺一次'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        OnClick = BtnFanoutClick
      end
      object FCapW1: TLabel
        Left = 0
        Top = 44
        Width = 60
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = 'W1'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValW1: TLabel
        Left = 0
        Top = 64
        Width = 200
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
      object FCapW2: TLabel
        Left = 240
        Top = 44
        Width = 60
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = 'W2'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValW2: TLabel
        Left = 240
        Top = 64
        Width = 200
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
      object FCapW3: TLabel
        Left = 480
        Top = 44
        Width = 60
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = 'W3'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValW3: TLabel
        Left = 480
        Top = 64
        Width = 200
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
      object FCapNote: TLabel
        Left = 0
        Top = 110
        Width = 940
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '客户端只写一次 DemoWorker，C4 按目录里三条记录各建一条 NoAuth 双隧道；派活时再由客户端轮转选一个。'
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
    Top = 456
    Width = 1088
    Height = 276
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
      Caption = '接单日志'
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
      Height = 234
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
        Height = 234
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
      Caption = '1424 · 服务端 · C4 同名三实例'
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

