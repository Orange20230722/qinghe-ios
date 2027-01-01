import SwiftUI
import PhotosUI
import UIKit

@main
@MainActor
struct QingheLedgerApp: App {
    @StateObject private var store = LedgerStore()

    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store)
        }
    }
}

private enum HomeTab: String, CaseIterable, Identifiable {
    case ledger = "明细"
    case stats = "统计"
    var id: String { rawValue }
    var icon: String { self == .ledger ? "list.bullet.rectangle.portrait.fill" : "chart.bar.xaxis" }
}

struct ContentView: View {
    @EnvironmentObject private var store: LedgerStore
    @State private var tab: HomeTab = .ledger
    @State private var showCamera = false
    @State private var selectedPhoto: PhotosPickerItem?

    var body: some View {
        ZStack {
            GlassBackdrop()
            if store.recognition != .idle {
                RecognitionOverlayView()
                    .transition(.opacity)
            } else {
                mainScreen
                    .transition(.opacity)
            }
            if let message = store.toastMessage {
                VStack {
                    Spacer()
                    Text(message)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18).padding(.vertical, 11)
                        .background(Capsule().fill(Color(hex: 0x213D33).opacity(0.90)))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.24), lineWidth: 1))
                        .shadow(color: .black.opacity(0.16), radius: 10, x: 0, y: 5)
                        .padding(.bottom, 93)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: store.recognition)
        .animation(.easeOut(duration: 0.20), value: store.toastMessage)
        .fullScreenCover(item: $store.draft) { draft in
            EntryEditorView(draft: draft).environmentObject(store)
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker(
                onImage: { image in
                    showCamera = false
                    store.startRecognition(image: image)
                },
                onCancel: { showCamera = false }
            )
            .ignoresSafeArea()
        }
        .onChange(of: selectedPhoto) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    await MainActor.run {
                        selectedPhoto = nil
                        store.startRecognition(image: image)
                    }
                } else {
                    await MainActor.run {
                        selectedPhoto = nil
                        store.showToast("这张图片无法读取，请换一张")
                    }
                }
            }
        }
    }

    private var mainScreen: some View {
        Group {
            if tab == .ledger {
                HomeView(
                    selectedPhoto: $selectedPhoto,
                    onCamera: {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            showCamera = true
                        } else {
                            store.showToast("此设备没有可用相机，请从相册选择")
                        }
                    }
                )
            } else {
                StatsView()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GlassTabBar(selection: $tab)
                .padding(.horizontal, 32)
                .padding(.top, 4)
                .padding(.bottom, 3)
        }
    }
}

private struct GlassTabBar: View {
    @Binding var selection: HomeTab
    var body: some View {
        HStack(spacing: 4) {
            ForEach(HomeTab.allCases) { item in
                let selected = selection == item
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) { selection = item }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: item.icon).font(.system(size: 16, weight: .semibold))
                        Text(item.rawValue).font(.system(size: 14, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(selected ? LumaStyle.green : LumaStyle.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background {
                        if selected {
                            Capsule().fill(.white.opacity(0.58))
                                .overlay(Capsule().strokeBorder(.white.opacity(0.8), lineWidth: 0.8))
                                .shadow(color: .black.opacity(0.07), radius: 5, x: 0, y: 2)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .glassSurface(cornerRadius: 31, tint: Color.white.opacity(0.15), shadow: true)
    }
}

struct RecognitionOverlayView: View {
    @EnvironmentObject private var store: LedgerStore

    var body: some View {
        ZStack {
            GlassBackdrop()
            switch store.recognition {
            case .processing(let preview):
                VStack(spacing: 0) {
                    if let name = preview, let image = storedImage(name) {
                        Image(uiImage: image).resizable().scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: 320)
                            .clipShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous).strokeBorder(.white.opacity(0.7), lineWidth: 1))
                            .shadow(color: LumaStyle.deepGreen.opacity(0.15), radius: 20, x: 0, y: 9)
                            .padding(.bottom, 28)
                    } else {
                        ZStack {
                            Circle().fill(.white.opacity(0.28))
                            Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1)
                            Image(systemName: "doc.text.viewfinder").font(.system(size: 42, weight: .medium)).foregroundStyle(LumaStyle.green)
                        }
                        .frame(width: 96, height: 96)
                        .padding(.bottom, 27)
                    }
                    ProgressView().tint(LumaStyle.green).scaleEffect(1.15)
                    Text("正在本机识别小票…")
                        .font(.system(size: 21, weight: .bold, design: .rounded)).foregroundStyle(LumaStyle.ink).padding(.top, 18)
                    Text("查找金额、日期和商户分类\n照片与文字不会离开手机")
                        .font(.system(size: 14)).foregroundStyle(LumaStyle.muted).multilineTextAlignment(.center).lineSpacing(4).padding(.top, 8)
                }
                .padding(.horizontal, 24)
            case .error(let preview, let message):
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        if let name = preview, let image = storedImage(name) {
                            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240)
                                .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 23, style: .continuous).strokeBorder(.white.opacity(0.7), lineWidth: 1))
                                .padding(.bottom, 24)
                        }
                        ZStack {
                            Circle().fill(Color(hex: 0xC76547).opacity(0.14))
                            Image(systemName: "exclamationmark.triangle").font(.system(size: 27, weight: .semibold)).foregroundStyle(LumaStyle.expense)
                        }
                        .frame(width: 64, height: 64)
                        Text("这次没认清楚")
                            .font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(LumaStyle.ink).padding(.top, 16)
                        Text(message).font(.system(size: 14)).foregroundStyle(LumaStyle.muted).multilineTextAlignment(.center).padding(.top, 7)
                        Button { store.useManualFallback() } label: {
                            Text("保留照片，手动填写").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(GlassPrimaryButtonStyle())
                        .padding(.top, 23)
                        Button { store.retryRecognition() } label: {
                            Text("再识别一次").font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(LumaStyle.green)
                                .frame(maxWidth: .infinity).frame(height: 50)
                                .glassSurface(cornerRadius: 18, tint: Color.white.opacity(0.04))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 10)
                        Button { store.cancelRecognition() } label: {
                            Text("取消并丢弃照片").font(.system(size: 13, weight: .medium)).foregroundStyle(LumaStyle.muted).padding(.vertical, 15)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 30)
                }
            case .idle:
                EmptyView()
            }
        }
    }

    private func storedImage(_ name: String) -> UIImage? {
        guard let url = store.receiptURL(name) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) } else { parent.onCancel() }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.onCancel() }
    }
}
