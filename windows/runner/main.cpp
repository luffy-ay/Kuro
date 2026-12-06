#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <string>

#include "app_links/app_links_plugin_c_api.h"
#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr const wchar_t kWindowTitle[] = L"Kuro";

bool WriteRegistryString(HKEY root, const std::wstring& subkey,
                         const wchar_t* value_name, const std::wstring& data) {
  HKEY key = nullptr;
  if (::RegCreateKeyExW(root, subkey.c_str(), 0, nullptr,
                        REG_OPTION_NON_VOLATILE, KEY_WRITE, nullptr, &key,
                        nullptr) != ERROR_SUCCESS) {
    return false;
  }
  const DWORD byte_count =
      static_cast<DWORD>((data.size() + 1) * sizeof(wchar_t));
  const LSTATUS status =
      ::RegSetValueExW(key, value_name, 0, REG_SZ,
                       reinterpret_cast<const BYTE*>(data.c_str()), byte_count);
  ::RegCloseKey(key);
  return status == ERROR_SUCCESS;
}

void RegisterUriScheme(const wchar_t* scheme) {
  wchar_t exe_path[MAX_PATH] = {};
  const DWORD len = ::GetModuleFileNameW(nullptr, exe_path, MAX_PATH);
  if (len == 0 || len >= MAX_PATH) {
    return;
  }
  const std::wstring base = std::wstring(L"Software\\Classes\\") + scheme;
  WriteRegistryString(HKEY_CURRENT_USER, base, nullptr, L"URL:Kuro Protocol");
  WriteRegistryString(HKEY_CURRENT_USER, base, L"URL Protocol", L"");
  WriteRegistryString(HKEY_CURRENT_USER, base + L"\\DefaultIcon", nullptr,
                      std::wstring(exe_path) + L",0");
  WriteRegistryString(HKEY_CURRENT_USER, base + L"\\shell\\open\\command",
                      nullptr, std::wstring(L"\"") + exe_path + L"\" \"%1\"");
}

bool SendAppLinkToInstance(const std::wstring& title) {
  HWND hwnd = ::FindWindow(L"FLUTTER_RUNNER_WIN32_WINDOW", title.c_str());
  if (!hwnd) {
    return false;
  }
  SendAppLink(hwnd);

  WINDOWPLACEMENT place = {sizeof(WINDOWPLACEMENT)};
  if (::GetWindowPlacement(hwnd, &place)) {
    switch (place.showCmd) {
      case SW_SHOWMAXIMIZED:
        ::ShowWindow(hwnd, SW_SHOWMAXIMIZED);
        break;
      case SW_SHOWMINIMIZED:
        ::ShowWindow(hwnd, SW_RESTORE);
        break;
      default:
        ::ShowWindow(hwnd, SW_NORMAL);
        break;
    }
  }
  ::SetForegroundWindow(hwnd);
  return true;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  if (SendAppLinkToInstance(kWindowTitle)) {
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  RegisterUriScheme(L"kuro");
  RegisterUriScheme(L"kuro-remote");
  RegisterUriScheme(L"zangetsu");
  RegisterUriScheme(L"zangetsu-remote");

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(kWindowTitle, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
