object FormChunkClient: TFormChunkClient
  Left = 0
  Top = 0
  Caption = 'ZNet 大流分片监视台 · 客户端（1405）'
  ClientHeight = 780
  ClientWidth = 1120
  Color = 15922165
  Constraints.MinHeight = 680
  Constraints.MinWidth = 920
  DoubleBuffered = True
  Font.Charset = DEFAULT_CHARSET
  Font.Color = 2105376
  Font.Height = -16
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  PixelsPerInch = 96
  TextHeight = 21
  object FHeader: TPanel
    Left = 0
    Top = 0
    Width = 1120
    Height = 76
    Align = alTop
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FTitle: TLabel
      Left = 24
      Top = 14
      Width = 480
      Height = 34
      AutoSize = False
      Caption = 'ZNet 大流分片监视台'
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
      Width = 640
      Height = 20
      AutoSize = False
      Caption = 'big stream：换个大小再发一次，看 1404 的进度条怎么走'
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
      Width = 60
      Height = 22
      Anchors = [akTop, akRight]
      AutoSize = False
      Caption = '1405'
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
    Top = 748
    Width = 1120
    Height = 32
    Align = alBottom
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 1
    object FStatusLeft: TLabel
      Left = 16
      Top = 8
      Width = 520
      Height = 18
      AutoSize = False
      Caption = '1405 · 客户端 · big stream 异步提交'
      Font.Charset = DEFAULT_CHARSET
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
      Anchors = [akTop, akRight]
      AutoSize = False
      Alignment = taRightJustify
      Caption = ''
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
  end
  object FCardConn: TPanel
    AlignWithMargins = True
    Left = 16
    Top = 88
    Width = 1088
    Height = 124
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alTop
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 2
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
      AutoSize = True
      Caption = '连接服务端'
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
      Height = 74
      Anchors = [akLeft, akTop, akRight, akBottom]
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapHost: TLabel
        Left = 0
        Top = 10
        AutoSize = True
        Caption = '主机'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FCapPort: TLabel
        Left = 254
        Top = 10
        AutoSize = True
        Caption = '端口'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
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
        Top = 51
        Width = 460
        Height = 22
        AutoSize = False
        Caption = '未连接'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FEdHost: TEdit
        Left = 44
        Top = 6
        Width = 190
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Text = '127.0.0.1'
      end
      object FEdPort: TEdit
        Left = 298
        Top = 6
        Width = 100
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        Text = '9940'
      end
      object FBtnConn: TButton
        Left = 416
        Top = 4
        Width = 120
        Height = 36
        Caption = '连接'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        TabOrder = 2
        OnClick = BtnConnClick
      end
      object FBtnDisc: TButton
        Left = 546
        Top = 4
        Width = 120
        Height = 36
        Caption = '断开'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 3
        OnClick = BtnDiscClick
      end
    end
  end
  object FCardSend: TPanel
    AlignWithMargins = True
    Left = 16
    Top = 216
    Width = 1088
    Height = 200
    Margins.Left = 16
    Margins.Top = 0
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alTop
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 3
    object FCardSendAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardSendTitle: TLabel
      Left = 20
      Top = 12
      AutoSize = True
      Caption = '选择负载大小'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardSendBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 158
      Anchors = [akLeft, akTop, akRight, akBottom]
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapS1: TLabel
        Left = 0
        Top = 10
        Width = 90
        Height = 22
        AutoSize = False
        Caption = '小包'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapS2: TLabel
        Left = 0
        Top = 54
        Width = 90
        Height = 22
        AutoSize = False
        Caption = '中包'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapS3: TLabel
        Left = 0
        Top = 98
        Width = 90
        Height = 22
        AutoSize = False
        Caption = '大包'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapSD1: TLabel
        Left = 96
        Top = 13
        Width = 360
        Height = 20
        AutoSize = False
        Caption = '256 KB 分片上传，观察服务端进度条推进'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FCapSD2: TLabel
        Left = 96
        Top = 57
        Width = 360
        Height = 20
        AutoSize = False
        Caption = '768 KB 分片上传，观察服务端进度条推进'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FCapSD3: TLabel
        Left = 96
        Top = 101
        Width = 360
        Height = 20
        AutoSize = False
        Caption = '1.5 MB 分片上传，观察服务端进度条推进'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FResS1: TLabel
        Left = 604
        Top = 13
        Width = 448
        Height = 20
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '待连接'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 11843774
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FResS2: TLabel
        Left = 604
        Top = 57
        Width = 448
        Height = 20
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '待连接'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 11843774
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FResS3: TLabel
        Left = 604
        Top = 101
        Width = 448
        Height = 20
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '待连接'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 11843774
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FBtnS1: TButton
        Tag = 0
        Left = 466
        Top = 7
        Width = 124
        Height = 32
        Caption = '发送 256 KB'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        OnClick = SendClick
      end
      object FBtnS2: TButton
        Tag = 1
        Left = 466
        Top = 51
        Width = 124
        Height = 32
        Caption = '发送 768 KB'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        OnClick = SendClick
      end
      object FBtnS3: TButton
        Tag = 2
        Left = 466
        Top = 95
        Width = 124
        Height = 32
        Caption = '发送 1.5 MB'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 2
        OnClick = SendClick
      end
    end
  end
  object FCardSum: TPanel
    AlignWithMargins = True
    Left = 16
    Top = 428
    Width = 1088
    Height = 112
    Margins.Left = 16
    Margins.Top = 0
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alTop
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 4
    object FCardSumAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardSumTitle: TLabel
      Left = 20
      Top = 12
      AutoSize = True
      Caption = '本次提交'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardSumBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 70
      Anchors = [akLeft, akTop, akRight, akBottom]
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FStatGrid: TGridPanel
        Left = 0
        Top = 0
        Width = 1052
        Height = 70
        Anchors = [akLeft, akTop, akRight]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        ColumnCollection = <
          item
            Value = 50.000000000000000000
          end
          item
            Value = 50.000000000000000000
          end>
        ControlCollection = <
          item
            Column = 0
            Control = FCapSum1
            Row = 0
          end
          item
            Column = 0
            Control = FValSum1
            Row = 1
          end
          item
            Column = 1
            Control = FCapSum2
            Row = 0
          end
          item
            Column = 1
            Control = FValSum2
            Row = 1
          end>
        RowCollection = <
          item
            Value = 26.000000000000000000
          end
          item
            Value = 44.000000000000000000
          end>
        TabOrder = 0
        object FCapSum1: TLabel
          Left = 0
          Top = 0
          AutoSize = True
          Caption = '提交条数'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValSum1: TLabel
          Left = 0
          Top = 0
          AutoSize = True
          Caption = '0'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -27
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapSum2: TLabel
          Left = 0
          Top = 0
          AutoSize = True
          Caption = '提交字节'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValSum2: TLabel
          Left = 0
          Top = 0
          AutoSize = True
          Caption = '0 B'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -27
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
      end
    end
  end
  object FCardLog: TPanel
    AlignWithMargins = True
    Left = 16
    Top = 552
    Width = 1088
    Height = 184
    Margins.Left = 16
    Margins.Top = 0
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alClient
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 5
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
      AutoSize = True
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
      Height = 142
      Anchors = [akLeft, akTop, akRight, akBottom]
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FMemo: TMemo
        Left = 0
        Top = 0
        Width = 1052
        Height = 142
        Anchors = [akLeft, akTop, akRight, akBottom]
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
