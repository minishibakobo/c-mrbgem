#include <stdexcept>
#include <string>
#include <vector>
#define JOIN_(a, b) a##b
#define JOIN(a, b) JOIN_(a, b)
extern "C" int shelf_total(int count) {
  std::vector<int> all;
  for (int i = 0; i < count; i++) all.push_back(i * STEP);
  int sum = 0;
  for (int each : all) sum += each;
  return sum;
}
extern "C" int JOIN(SIDE, _total)(int count) {
  try {
    if (count < 0) throw std::invalid_argument("negative");
    return shelf_total(count);
  } catch (const std::exception &) {
    return -1;
  }
}
extern "C" const char *JOIN(SIDE, _label)(int number) {
  static std::string name;
  name = "shelf " + std::to_string(number * STEP);
  return name.c_str();
}
