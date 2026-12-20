object FormFileClient: TFormFileClient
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
      Width = 520
      Height = 34
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = 'ZNet 双隧道文件服务'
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
      Width = 720
      Height = 20
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '两条链路各自连对面的另一个端口，配对之后文件系统才打开'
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
      Caption = '1403'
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
    Height = 186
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
      Caption = '连接双隧道'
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
      Height = 144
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
        Width = 170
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
      object FCapRecv: TLabel
        Left = 228
        Top = 10
        Width = 64
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '接收隧道'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdRecv: TEdit
        Text = '9931'
        Left = 296
        Top = 6
        Width = 96
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FCapSend: TLabel
        Left = 408
        Top = 10
        Width = 64
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '发送隧道'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdSend: TEdit
        Text = '9930'
        Left = 476
        Top = 6
        Width = 96
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FBtnConn: TButton
        Left = 588
        Top = 4
        Width = 150
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '连接双隧道'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        OnClick = BtnConnClick
      end
      object FBtnDisc: TButton
        Left = 746
        Top = 4
        Width = 150
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '断开双隧道'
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
        Top = 58
        Width = 12
        Height = 12
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stCircle
      end
      object FState: TLabel
        Left = 22
        Top = 54
        Width = 560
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
      object FCapMap: TLabel
        Left = 0
        Top = 84
        Width = 1052
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '端口对应关系：本端接收隧道 → 服务端发送端口；本端发送隧道 → 服务端接收端口。'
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
  object FCardActBox: TPanel
    Left = 16
    Top = 286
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
    object FCardActAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardActTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '文件操作'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardActBody: TPanel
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
      object FCapFile: TLabel
        Left = 0
        Top = 10
        Width = 60
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '文件名'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdFile: TEdit
        Left = 64
        Top = 6
        Width = 260
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Text = '_1402_FileServer_payload.bin'
      end
      object FBtnInfo: TButton
        Left = 340
        Top = 4
        Width = 150
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '查询文件信息'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        OnClick = BtnInfoClick
        Enabled = False
      end
      object FBtnPull: TButton
        Left = 504
        Top = 4
        Width = 150
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '下载并校验'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        OnClick = BtnPullClick
        Enabled = False
      end
      object FCapInfo: TLabel
        Left = 0
        Top = 56
        Width = 1052
        Height = 22
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '信息：－'
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
        AutoSize = False
      end
      object FCapPull: TLabel
        Left = 0
        Top = 86
        Width = 1052
        Height = 22
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '下载：－'
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
        AutoSize = False
      end
    end
  end
  object FCardStatusBox: TPanel
    Left = 16
    Top = 476
    Width = 1088
    Height = 168
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardStatusAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardStatusTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '库状态流（配对被拒时看这里）'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardStatusBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 126
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCapStream: TLabel
        Left = 0
        Top = 2
        Width = 1052
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '等待连接。'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
        AutoSize = False
      end
      object FMemoStatus: TMemo
        Left = 0
        Top = 24
        Width = 1052
        Height = 102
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
  object FCardLogBox: TPanel
    Left = 16
    Top = 656
    Width = 1088
    Height = 76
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
      Height = 34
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
        Height = 144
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
      Caption = '1403 · 客户端 · 双隧道文件系统'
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

