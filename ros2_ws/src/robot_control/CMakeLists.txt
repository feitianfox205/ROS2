cmake_minimum_required(VERSION 3.8)
project(robot_control)

if(CMAKE_COMPILER_IS_GNUCXX OR CMAKE_CXX_COMPILER_ID MATCHES "Clang")
  add_compile_options(-Wall -Wextra -Wpedantic)
endif()

# find dependencies
find_package(ament_cmake REQUIRED)
find_package(rclcpp REQUIRED)

if(BUILD_TESTING)
  find_package(ament_lint_auto REQUIRED)
  # the following line skips the linter which checks for copyrights
  # comment the line when a copyright and license is added to all source files
  set(ament_cmake_copyright_FOUND TRUE)
  # the following line skips cpplint (only works in a git repo)
  # comment the line when this package is in a git repo and when
  # a copyright and license is added to all source files
  set(ament_cmake_cpplint_FOUND TRUE)
  ament_lint_auto_find_test_dependencies()
endif()

add_executable(robot_probe src/robot_probe.cpp)
add_executable(patrol_robot src/patrol_robot.cpp)
ament_target_dependencies(robot_probe rclcpp)
ament_target_dependencies(patrol_robot rclcpp)
target_include_directories(robot_probe  PRIVATE
 include
)

target_include_directories(patrol_robot  PRIVATE
 include
)

install(TARGETS robot_probe patrol_robot
 DESTINATION lib/${PROJECT_NAME}
)
ament_package()
